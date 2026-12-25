using System;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.World;

namespace VAT.Runtime.World
{
    [DisallowMultipleComponent]
    public sealed class WorldStreamingManager : MonoBehaviour
    {
        [Serializable]
        private sealed class AreaRoot
        {
            public string id;
            public GameObject root;
        }

        [SerializeField] private OpenWorldPlayerController player;
        [SerializeField] private TextAsset regions;
        [SerializeField] private TextAsset dungeons;
        [SerializeField] private TextAsset pointsOfInterest;
        [SerializeField] private TextAsset climates;
        [SerializeField] private AreaRoot[] regionRoots = Array.Empty<AreaRoot>();
        [SerializeField] private AreaRoot[] poiRoots = Array.Empty<AreaRoot>();
        [SerializeField] private Material terrainMaterial;
        [SerializeField] private Material grassMaterial;
        [SerializeField] private bool generateTerrain = true;

        private readonly Dictionary<Vector2Int, MeshFilter> chunks = new Dictionary<Vector2Int, MeshFilter>();
        private readonly List<Vector2Int> stale = new List<Vector2Int>();
        private readonly Dictionary<Vector2Int, MeshFilter> grass = new Dictionary<Vector2Int, MeshFilter>();
        private readonly List<MeshFilter> vista = new List<MeshFilter>();
        private readonly Dictionary<string, GameObject> regionObjects = new Dictionary<string, GameObject>();
        private readonly Dictionary<string, GameObject> poiObjects = new Dictionary<string, GameObject>();
        private WorldAreaStreamer streamer;
        private Material fallbackMaterial;
        private Vector2Int? lastCell;
        private Vector2Int? grassCell;
        private const int ChunkSize = 192;
        private const int GrassTile = 20;

        public WorldDatabase Database { get; private set; }
        public WorldClimateClock Clock { get; private set; }
        public WorldRegion ActiveRegion { get; private set; }
        public event Action<WorldStreamDelta> StreamChanged;

        public void Configure(OpenWorldPlayerController controller, TextAsset geography, TextAsset domains, TextAsset pois, TextAsset weather)
        {
            player = controller;
            regions = geography; dungeons = domains; pointsOfInterest = pois; climates = weather;
        }

        public void SetTerrainMaterial(Material material) => terrainMaterial = material;
        public void SetGrassMaterial(Material material) => grassMaterial = material;

        public void RegisterRegionRoot(string id, GameObject root)
        {
            Array.Resize(ref regionRoots, regionRoots.Length + 1);
            regionRoots[regionRoots.Length - 1] = new AreaRoot { id = id, root = root };
        }

        private void Awake()
        {
            if (!player || !regions || !dungeons || !pointsOfInterest || !climates)
            {
                Debug.LogError("Atribua o explorador e os quatro arquivos de dados do mundo.", this);
                enabled = false;
                return;
            }
            Database = WorldDataLoader.LoadJson(regions.text, dungeons.text, pointsOfInterest.text, climates.text);
            Clock = new WorldClimateClock(Database);
            streamer = new WorldAreaStreamer(Database);
            Populate(regionRoots, regionObjects); Populate(poiRoots, poiObjects);
            player.AttachWorld(this);
            Refresh(player.transform.position);
        }

        private static void Populate(AreaRoot[] entries, Dictionary<string, GameObject> lookup)
        {
            foreach (var entry in entries)
            {
                if (entry == null || !entry.root || string.IsNullOrWhiteSpace(entry.id)) continue;
                entry.root.SetActive(false);
                lookup.Add(entry.id, entry.root);
            }
        }

        private void LateUpdate()
        {
            if (player == null || player.State.ActiveDungeon != null) return;
            Refresh(player.transform.position);
            Clock.Advance(Time.deltaTime, ActiveRegion?.Id);
        }

        public bool IsPoiActive(string id) => streamer != null && streamer.IsPoiActive(id);

        internal Vector3 GroundPosition(WorldPoint point) =>
            new Vector3(point.X, Mathf.Max(point.Y, Database.Elevation(point.X, point.Z)), point.Z);

        public void Refresh(Vector3 position)
        {
            if (streamer == null) return;
            var delta = streamer.Update(ToCore(position));
            var previousRegion = ActiveRegion;
            ActiveRegion = delta.ActiveRegion;
            if (ActiveRegion != null) player.State.DiscoverRegion(ActiveRegion.Id);
            Apply(regionObjects, delta.Loaded, true); Apply(regionObjects, delta.Unloaded, false);
            Apply(poiObjects, delta.ActivatedPois, true); Apply(poiObjects, delta.DeactivatedPois, false);
            if (generateTerrain)
            {
                RefreshTerrain(position);
                if (grassMaterial) RefreshGrass(position);
            }
            if (previousRegion != ActiveRegion || delta.Loaded.Count + delta.Unloaded.Count + delta.ActivatedPois.Count + delta.DeactivatedPois.Count > 0)
                StreamChanged?.Invoke(delta);
        }

        private static void Apply(Dictionary<string, GameObject> entries, IReadOnlyList<string> ids, bool value)
        {
            foreach (var id in ids) if (entries.TryGetValue(id, out var root)) root.SetActive(value);
        }

        private void RefreshTerrain(Vector3 position)
        {
            var cell = new Vector2Int(Mathf.FloorToInt(position.x / ChunkSize), Mathf.FloorToInt(position.z / ChunkSize));
            if (lastCell == cell) return;
            lastCell = cell;
            stale.Clear();
            foreach (var entry in chunks)
                if (Mathf.Abs(entry.Key.x - cell.x) > 1 || Mathf.Abs(entry.Key.y - cell.y) > 1) stale.Add(entry.Key);
            foreach (var key in stale)
            {
                Release(chunks[key]);
                chunks.Remove(key);
            }
            for (var y = -1; y <= 1; y++)
            for (var x = -1; x <= 1; x++)
            {
                var key = cell + new Vector2Int(x, y);
                if (!chunks.ContainsKey(key)) AddChunk(key);
            }
            foreach (var patch in vista) Release(patch);
            vista.Clear();
            for (var scale = 3; scale <= 9; scale *= 3)
            {
                var size = ChunkSize * scale;
                for (var j = -1; j <= 1; j++)
                for (var i = -1; i <= 1; i++)
                {
                    if (i == 0 && j == 0) continue;
                    var x = cell.x * ChunkSize + ChunkSize / 2 + i * size - size / 2;
                    var z = cell.y * ChunkSize + ChunkSize / 2 + j * size - size / 2;
                    var mesh = WorldSurfaceMesh.Build(Database, x, z, size, size, 36);
                    vista.Add(AddSurface("Relevo distante", x, z, mesh, terrainMaterial ? terrainMaterial : fallbackMaterial));
                }
            }
        }

        private void AddChunk(Vector2Int key)
        {
            var x = key.x * ChunkSize;
            var z = key.y * ChunkSize;
            if (!terrainMaterial && !fallbackMaterial)
            {
                var shader = Shader.Find("Universal Render Pipeline/Lit");
                if (shader) fallbackMaterial = new Material(shader) { color = new Color(.31f, .35f, .23f) };
            }
            var mesh = WorldSurfaceMesh.Build(Database, x, z, ChunkSize, ChunkSize, 48);
            var filter = AddSurface($"Terreno {key.x}, {key.y}", x, z, mesh, terrainMaterial ? terrainMaterial : fallbackMaterial);
            filter.gameObject.AddComponent<MeshCollider>().sharedMesh = mesh;
            chunks.Add(key, filter);
        }

        private void RefreshGrass(Vector3 position)
        {
            var cell = new Vector2Int(Mathf.FloorToInt(position.x / GrassTile), Mathf.FloorToInt(position.z / GrassTile));
            if (grassCell == cell) return;
            grassCell = cell;
            stale.Clear();
            foreach (var item in grass)
                if (Mathf.Abs(item.Key.x - cell.x) > 2 || Mathf.Abs(item.Key.y - cell.y) > 2) stale.Add(item.Key);
            foreach (var key in stale) { Release(grass[key]); grass.Remove(key); }
            for (var j = -2; j <= 2; j++)
            for (var i = -2; i <= 2; i++)
            {
                var key = cell + new Vector2Int(i, j);
                if (grass.ContainsKey(key)) continue;
                var x = key.x * GrassTile;
                var z = key.y * GrassTile;
                var mesh = WorldSurfaceMesh.BuildGrass(Database, x, z, GrassTile);
                if (mesh.vertexCount == 0) { Destroy(mesh); grass.Add(key, null); continue; }
                var filter = AddSurface("Capim", x, z, mesh, grassMaterial);
                filter.GetComponent<MeshRenderer>().shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                grass.Add(key, filter);
            }
        }

        private MeshFilter AddSurface(string label, int x, int z, Mesh mesh, Material material)
        {
            var root = new GameObject(label);
            root.transform.SetParent(transform, false);
            root.transform.position = new Vector3(x, 0, z);
            var filter = root.AddComponent<MeshFilter>();
            filter.sharedMesh = mesh;
            root.AddComponent<MeshRenderer>().sharedMaterial = material;
            return filter;
        }

        private static void Release(MeshFilter filter)
        {
            if (!filter) return;
            filter.gameObject.SetActive(false);
            Destroy(filter.sharedMesh);
            Destroy(filter.gameObject);
        }

        private void OnDestroy()
        {
            foreach (var chunk in chunks.Values) if (chunk) Destroy(chunk.sharedMesh);
            foreach (var patch in vista) if (patch) Destroy(patch.sharedMesh);
            foreach (var patch in grass.Values) if (patch) Destroy(patch.sharedMesh);
            if (fallbackMaterial) Destroy(fallbackMaterial);
        }

        internal static System.Numerics.Vector3 ToCore(Vector3 v) => new System.Numerics.Vector3(v.x, v.y, v.z);
        internal static Vector3 ToUnity(System.Numerics.Vector3 v) => new Vector3(v.X, v.Y, v.Z);
    }
}
