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
        [SerializeField] private bool generateTerrain = true;

        private readonly Dictionary<Vector2Int, MeshFilter> chunks = new Dictionary<Vector2Int, MeshFilter>();
        private readonly List<Vector2Int> stale = new List<Vector2Int>();
        private readonly Dictionary<string, GameObject> regionObjects = new Dictionary<string, GameObject>();
        private readonly Dictionary<string, GameObject> poiObjects = new Dictionary<string, GameObject>();
        private WorldAreaStreamer streamer;
        private Material fallbackMaterial;
        private Vector2Int? lastCell;
        private const int ChunkSize = 192;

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

        public void Refresh(Vector3 position)
        {
            if (streamer == null) return;
            var delta = streamer.Update(ToCore(position));
            var previousRegion = ActiveRegion;
            ActiveRegion = delta.ActiveRegion;
            if (ActiveRegion != null) player.State.DiscoverRegion(ActiveRegion.Id);
            Apply(regionObjects, delta.Loaded, true); Apply(regionObjects, delta.Unloaded, false);
            Apply(poiObjects, delta.ActivatedPois, true); Apply(poiObjects, delta.DeactivatedPois, false);
            if (generateTerrain) RefreshTerrain(position);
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
                if (Mathf.Abs(entry.Key.x - cell.x) > 2 || Mathf.Abs(entry.Key.y - cell.y) > 2) stale.Add(entry.Key);
            foreach (var key in stale)
            {
                var item = chunks[key];
                Destroy(item.gameObject); Destroy(item.sharedMesh); chunks.Remove(key);
            }
            for (var y = -1; y <= 1; y++)
            for (var x = -1; x <= 1; x++)
            {
                var key = cell + new Vector2Int(x, y);
                if (!chunks.ContainsKey(key)) AddChunk(key);
            }
        }

        private void AddChunk(Vector2Int key)
        {
            var x = key.x * ChunkSize;
            var z = key.y * ChunkSize;
            var root = new GameObject($"Terreno {key.x}, {key.y}");
            root.transform.SetParent(transform, false);
            root.transform.position = new Vector3(x, 0, z);
            var mesh = WorldSurfaceMesh.Build(Database, x, z, ChunkSize, ChunkSize, 48);
            var filter = root.AddComponent<MeshFilter>();
            filter.sharedMesh = mesh;
            var renderer = root.AddComponent<MeshRenderer>();
            if (!terrainMaterial && !fallbackMaterial)
            {
                var shader = Shader.Find("Universal Render Pipeline/Lit");
                if (shader) fallbackMaterial = new Material(shader) { color = new Color(.31f, .35f, .23f) };
            }
            renderer.sharedMaterial = terrainMaterial ? terrainMaterial : fallbackMaterial;
            root.AddComponent<MeshCollider>().sharedMesh = mesh;
            chunks.Add(key, filter);
        }

        private void OnDestroy()
        {
            foreach (var chunk in chunks.Values) if (chunk) Destroy(chunk.sharedMesh);
            if (fallbackMaterial) Destroy(fallbackMaterial);
        }

        internal static System.Numerics.Vector3 ToCore(Vector3 v) => new System.Numerics.Vector3(v.x, v.y, v.z);
        internal static Vector3 ToUnity(System.Numerics.Vector3 v) => new Vector3(v.X, v.Y, v.Z);
    }
}
