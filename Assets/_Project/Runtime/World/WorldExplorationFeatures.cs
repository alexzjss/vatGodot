using System.Collections.Generic;
using UnityEngine;
using VAT.Core.World;

namespace VAT.Runtime.World
{
    public sealed class WorldExplorationFeatures : MonoBehaviour
    {
        [SerializeField] private WorldStreamingManager world;
        [SerializeField] private OpenWorldPlayerController player;
        [SerializeField] private Material stone;

        private readonly Dictionary<string, GameObject> markers = new Dictionary<string, GameObject>();
        private GameObject domino;
        private Material glow;
        private Material bronze;
        private Material glass;

        public void Configure(WorldStreamingManager manager, OpenWorldPlayerController explorer, Material masonry)
        {
            world = manager; player = explorer; stone = masonry;
        }

        private void OnEnable()
        {
            if (world) world.StreamChanged += OnStream;
        }

        private void OnDisable()
        {
            if (world) world.StreamChanged -= OnStream;
        }

        private void Start()
        {
            if (!world || !player || world.Database == null) return;
            var shader = stone ? stone.shader : Shader.Find("Universal Render Pipeline/Lit");
            if (!shader) return;
            glow = CreateMaterial(shader, new Color(.33f, .62f, .74f));
            glow.EnableKeyword("_EMISSION");
            glow.SetColor("_EmissionColor", new Color(.18f, .41f, .52f));
            bronze = CreateMaterial(shader, new Color(.26f, .19f, .13f));
            glass = CreateMaterial(shader, new Color(.44f, .67f, .75f, .19f));
            glass.SetFloat("_Surface", 1);
            glass.SetFloat("_SrcBlend", (int)UnityEngine.Rendering.BlendMode.SrcAlpha);
            glass.SetFloat("_DstBlend", (int)UnityEngine.Rendering.BlendMode.OneMinusSrcAlpha);
            glass.SetFloat("_ZWrite", 0);
            glass.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
            glass.renderQueue = 3000;

            foreach (var poi in world.Database.PointsOfInterest.Values)
                if (world.IsPoiActive(poi.Id)) Activate(poi.Id);
            UpdateDomino();
        }

        private void OnStream(WorldStreamDelta delta)
        {
            if (!glow) return;
            foreach (var id in delta.ActivatedPois) Activate(id);
            foreach (var id in delta.DeactivatedPois)
            {
                if (!markers.TryGetValue(id, out var marker)) continue;
                marker.SetActive(false);
                Destroy(marker);
                markers.Remove(id);
            }
            UpdateDomino();
        }

        private void LateUpdate()
        {
            if (!player || !world || world.Clock == null) return;
            foreach (var item in markers)
            {
                var poi = world.Database.PointsOfInterest[item.Key];
                if (poi.Kind == WorldPoiKind.IronCrow)
                    item.Value.SetActive(!player.State.HasCollectedIronCrow(poi.Id) &&
                        (!poi.NightOnly || world.Clock.Phase == WorldPhase.Night));
            }
        }

        private void Activate(string id)
        {
            if (markers.ContainsKey(id)) return;
            var poi = world.Database.PointsOfInterest[id];
            if (poi.Kind != WorldPoiKind.Camp && poi.Kind != WorldPoiKind.Inn && poi.Kind != WorldPoiKind.Resonance &&
                poi.Kind != WorldPoiKind.Waypoint && poi.Kind != WorldPoiKind.Viewpoint && poi.Kind != WorldPoiKind.Signpost &&
                poi.Kind != WorldPoiKind.IronCrow) return;

            var root = new GameObject(poi.Name).transform;
            root.SetParent(transform, false);
            root.position = WorldStreamingManager.ToUnity(poi.Position);
            markers.Add(id, root.gameObject);

            switch (poi.Kind)
            {
                case WorldPoiKind.Inn:
                case WorldPoiKind.Camp:
                    Shape(root, PrimitiveType.Cylinder, Vector3.up * .18f, new Vector3(1.4f, .18f, 1.4f), stone);
                    Shape(root, PrimitiveType.Sphere, Vector3.up * .43f, new Vector3(.52f, .33f, .59f), bronze);
                    break;
                case WorldPoiKind.Signpost:
                    Shape(root, PrimitiveType.Cube, Vector3.up, new Vector3(.15f, 2, .14f), bronze);
                    Shape(root, PrimitiveType.Cube, Vector3.up * 1.65f, new Vector3(1.12f, .25f, .16f), bronze);
                    break;
                case WorldPoiKind.IronCrow:
                    Shape(root, PrimitiveType.Sphere, Vector3.zero, new Vector3(.32f, .43f, .50f), bronze);
                    Shape(root, PrimitiveType.Sphere, new Vector3(0, .25f, .14f), new Vector3(.23f, .26f, .26f), bronze);
                    break;
                default:
                    Shape(root, PrimitiveType.Cylinder, Vector3.up * .23f, new Vector3(2, .2f, 2), stone);
                    Shape(root, PrimitiveType.Cube, Vector3.up * 1.18f, new Vector3(.75f, 1.9f, .75f),
                        poi.Kind == WorldPoiKind.Viewpoint ? bronze : glow).localRotation = Quaternion.Euler(0, 45, 0);
                    break;
            }
        }

        private void UpdateDomino()
        {
            if (!player || !world.Database.Regions.TryGetValue("domino-city", out var city) ||
                !world.Database.Roads.TryGetValue("domino-glass-tunnel", out var road)) return;
            var region = world.ActiveRegion?.Id;
            var pos = player.transform.position;
            var entrance = road.Points[0];
            var close = region == "domino-city" || region == "domino-tunel" ||
                (new Vector2(pos.x - entrance.X, pos.z - entrance.Z)).sqrMagnitude < 900 * 900;
            if (!close)
            {
                if (domino) { domino.SetActive(false); Destroy(domino); domino = null; }
                return;
            }
            if (domino) return;

            domino = new GameObject("Domino City — galeria e cúpula");
            domino.transform.SetParent(transform, false);
            for (var i = 1; i < road.Points.Count; i++)
            {
                var a = WorldStreamingManager.ToUnity(road.Points[i - 1].Position);
                var b = WorldStreamingManager.ToUnity(road.Points[i].Position);
                var length = Vector3.Distance(a, b);
                if (length < .01f) continue;
                var mid = Vector3.Lerp(a, b, .5f);
                var floor = Shape(domino.transform, PrimitiveType.Cube, mid - Vector3.up * .23f,
                    new Vector3(road.HalfWidth * 2, .46f, length + .15f), stone, true);
                floor.rotation = Quaternion.LookRotation(b - a);
                foreach (var side in new[] { -1, 1 })
                {
                    var border = Shape(domino.transform, PrimitiveType.Cube, mid + floor.right * road.HalfWidth * side + Vector3.up * 1.8f,
                        new Vector3(.2f, 3.6f, length + .15f), glass, true);
                    border.rotation = floor.rotation;
                }
            }
            var center = WorldStreamingManager.ToUnity(city.Center.Position);
            Shape(domino.transform, PrimitiveType.Cylinder, center - Vector3.up * .6f, new Vector3(298, .6f, 298), stone, true);
            Shape(domino.transform, PrimitiveType.Sphere, center + Vector3.up * 21, new Vector3(312, 74, 312), glass);
        }

        private static Material CreateMaterial(Shader shader, Color color) => new Material(shader) { color = color };

        private static Transform Shape(Transform par, PrimitiveType type, Vector3 pos, Vector3 scale, Material material, bool solid = false)
        {
            var shape = GameObject.CreatePrimitive(type);
            shape.transform.SetParent(par, false);
            shape.transform.localPosition = pos;
            shape.transform.localScale = scale;
            shape.GetComponent<MeshRenderer>().sharedMaterial = material;
            if (!solid) Destroy(shape.GetComponent<Collider>());
            return shape.transform;
        }

        private void OnDestroy()
        {
            if (glow) Destroy(glow);
            if (bronze) Destroy(bronze);
            if (glass) Destroy(glass);
        }
    }
}
