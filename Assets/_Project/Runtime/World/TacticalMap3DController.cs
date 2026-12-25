using System;
using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.World;

namespace VAT.Runtime.World
{
    [DisallowMultipleComponent]
    public sealed class TacticalMap3DController : MonoBehaviour
    {
        [SerializeField] private OpenWorldPlayerController player;
        [SerializeField] private Camera mapCamera;
        [SerializeField] private Camera gameplayCamera;
        [SerializeField] private Shader reliefShader;
        [SerializeField, Range(0, 31)] private int mapLayer = 30;

        private static readonly string[] Tabs = { "Tudo", "Missões", "Viagem rápida", "Domínios", "Segredos" };
        private Material surfaceMaterial;
        private Material volumeMaterial;
        private MeshFilter surface;
        private Transform volumes;
        private Texture2D satellite;
        private Vector2 tile;
        private float extent;
        private bool opened;
        private bool gameplayWasEnabled;
        private bool dirty;
        private TacticalMapModel Model => player ? player.Map : null;

        public void Configure(OpenWorldPlayerController controller, Camera tacticalCamera, Camera explorationCamera, Shader shader)
        {
            player = controller; mapCamera = tacticalCamera; gameplayCamera = explorationCamera;
            reliefShader = shader;
        }

        private void Awake()
        {
            if (mapCamera) mapCamera.enabled = false;
        }

        private void Update()
        {
            if (Model?.Database == null || !mapCamera) return;
            var keyboard = Keyboard.current;
            if (keyboard != null && (keyboard.mKey.wasPressedThisFrame || (opened && keyboard.escapeKey.wasPressedThisFrame)))
                SetOpen(!opened);
            if (!opened) return;

            var mouse = Mouse.current;
            if (mouse != null)
            {
                var delta = mouse.delta.ReadValue();
                var wheel = mouse.scroll.ReadValue().y;
                var rotate = mouse.rightButton.isPressed || (mouse.leftButton.isPressed && keyboard != null && keyboard.leftShiftKey.isPressed);
                if (rotate || wheel != 0)
                    Model.SetView(Model.Zoom * Mathf.Exp(-wheel * .0018f),
                        Model.Pitch - (rotate ? delta.y * .15f : 0), Model.Heading + (rotate ? delta.x * .22f : 0));
                else if (mouse.middleButton.isPressed)
                {
                    var offset = Quaternion.Euler(0, Model.Heading, 0) * new Vector3(-delta.x, 0, -delta.y);
                    Model.SetFocus(Model.Focus.X + offset.x * Model.Zoom / 900, Model.Focus.Z + offset.z * Model.Zoom / 900);
                }
            }
            SetCamera();
            RefreshTerrain();
        }

        public void SetOpen(bool value)
        {
            if (opened == value || Model?.Database == null || !mapCamera) return;
            opened = value;
            player.SetMapOpen(value);
            mapCamera.enabled = value;
            if (volumes) volumes.gameObject.SetActive(value);
            if (surface) surface.gameObject.SetActive(value);
            if (!value)
            {
                if (gameplayCamera) gameplayCamera.enabled = gameplayWasEnabled;
                return;
            }
            if (gameplayCamera)
            {
                gameplayWasEnabled = gameplayCamera.enabled;
                gameplayCamera.enabled = false;
            }
            mapCamera.cullingMask = 1 << mapLayer;
            mapCamera.clearFlags = CameraClearFlags.SolidColor;
            mapCamera.backgroundColor = new Color(.08f, .13f, .15f);
            mapCamera.farClipPlane = 180000;
            mapCamera.nearClipPlane = 5;
            Model.SetFocus(Model.PlayerPosition.X, Model.PlayerPosition.Z);
            if (!surface) BuildObjects();
            dirty = true;
        }

        private void SetCamera()
        {
            var focus = WorldStreamingManager.ToUnity(Model.Focus);
            var orientation = Quaternion.Euler(Model.Pitch, Model.Heading, 0);
            mapCamera.transform.SetPositionAndRotation(focus - orientation * Vector3.forward * Model.Zoom, orientation);
        }

        private GameObject Make(string label, Transform parent)
        {
            var obj = new GameObject(label) { layer = mapLayer };
            obj.transform.SetParent(parent, false);
            return obj;
        }

        private void BuildObjects()
        {
            var shader = reliefShader ? reliefShader : Shader.Find("VAT/TacticalMapRelief");
            surfaceMaterial = new Material(shader);
            volumeMaterial = new Material(shader);
            volumeMaterial.SetColor("_BaseColor", new Color(.55f, .52f, .44f));
            var ground = Make("Relevo do mapa", transform);
            surface = ground.AddComponent<MeshFilter>();
            ground.AddComponent<MeshRenderer>().sharedMaterial = surfaceMaterial;
            volumes = Make("Marcos em volume", transform).transform;
            foreach (var item in Model.BuiltVolumes)
            {
                var shape = GameObject.CreatePrimitive(item.Kind == "dome" ? PrimitiveType.Sphere : PrimitiveType.Cube);
                shape.name = item.Kind;
                shape.layer = mapLayer;
                shape.transform.SetParent(volumes, false);
                shape.transform.SetPositionAndRotation(WorldStreamingManager.ToUnity(item.Center.Position), Quaternion.Euler(0, item.Yaw, 0));
                shape.transform.localScale = WorldStreamingManager.ToUnity(item.Size.Position);
                shape.GetComponent<Renderer>().sharedMaterial = volumeMaterial;
                Destroy(shape.GetComponent<Collider>());
                if (item.Kind == "pyramid") shape.GetComponent<MeshFilter>().sharedMesh = Pyramid();
            }
        }

        private static Mesh Pyramid()
        {
            var mesh = new Mesh();
            mesh.vertices = new[] { new Vector3(-.5f, -.5f, -.5f), new Vector3(.5f, -.5f, -.5f),
                new Vector3(.5f, -.5f, .5f), new Vector3(-.5f, -.5f, .5f), new Vector3(0, .5f, 0) };
            mesh.triangles = new[] { 1, 0, 4, 2, 1, 4, 3, 2, 4, 0, 3, 4 };
            mesh.RecalculateNormals();
            return mesh;
        }

        private void RefreshTerrain()
        {
            var nextExtent = 512 * Mathf.Pow(2, Mathf.Ceil(Mathf.Log(Model.Zoom * 4 / 512, 2)));
            var tileSide = nextExtent / 4;
            var nextTile = new Vector2(Mathf.Round(Model.Focus.X / tileSide) * tileSide, Mathf.Round(Model.Focus.Z / tileSide) * tileSide);
            if (!dirty && nextExtent == extent && nextTile == tile) return;
            dirty = false; extent = nextExtent; tile = nextTile;
            var x = tile.x - extent / 2;
            var z = tile.y - extent / 2;
            surface.transform.position = new Vector3(x, 0, z);
            if (surface.sharedMesh) Destroy(surface.sharedMesh);
            if (satellite) Destroy(satellite);
            surface.sharedMesh = WorldSurfaceMesh.Build(Model.Database, x, z, extent, extent, 112, true);
            satellite = new Texture2D(144, 144, TextureFormat.RGBA32, false) { wrapMode = TextureWrapMode.Clamp };
            var colors = new Color[144 * 144];
            var step = extent / 144;
            var bounds = Model.Database.Terrain[0].Bounds;
            for (var j = 0; j < 144; j++)
            for (var i = 0; i < 144; i++)
            {
                var sx = x + step * (i + .5f);
                var sz = z + step * (j + .5f);
                var h = bounds.Contains(sx, sz) ? Model.Elevation(sx, sz) : 0;
                var region = Model.Database.FindRegion(sx, sz);
                var revealed = Model.IsRegionVisible(region?.Id, player.State);
                var color = h < WorldDatabase.WaterLevel ? new Color(.11f, .20f, .24f) : Color.Lerp(new Color(.28f, .31f, .24f),
                    new Color(.57f, .54f, .47f), Mathf.InverseLerp(15, 125, h));
                var shade = Mathf.Clamp((h - Model.Elevation(sx - step, sz - step)) / 75, -.28f, .28f);
                var contour = Mathf.Repeat(h, h < WorldDatabase.WaterLevel ? 3 : 18) < .85f ? -.07f : 0;
                var fog = h > WorldDatabase.WaterLevel && !revealed ? .60f : 1;
                colors[j * 144 + i] = color * ((1 + shade + contour) * fog);
            }
            satellite.SetPixels(colors); satellite.Apply(false);
            surfaceMaterial.SetTexture("_BaseMap", satellite);
        }

        private void OnGUI()
        {
            if (!opened || Model?.Database == null || !mapCamera) return;
            DrawMapPins();
            GUILayout.BeginArea(new Rect(16, 15, Mathf.Min(Screen.width - 32, 675), 72), GUI.skin.box);
            GUILayout.BeginHorizontal();
            for (var i = 0; i < Tabs.Length; i++)
            {
                var tab = (MapTab)i;
                var before = GUI.color;
                if (Model.Tab == tab) GUI.color = new Color(.73f, .87f, 1);
                if (GUILayout.Button(Tabs[i])) Model.SetTab(tab);
                GUI.color = before;
            }
            GUILayout.EndHorizontal();
            GUILayout.Label($"N  •  {Mathf.Repeat(180 - Model.Heading, 360):000}°     Mapa único  /  {Model.Zoom:0} m");
            GUILayout.EndArea();

            var region = Model.Database.FindRegion(Model.Focus.X, Model.Focus.Z);
            var waypoint = Model.ActiveQuestWaypoint;
            var width = Mathf.Min(315, Screen.width - 32);
            GUILayout.BeginArea(new Rect(16, Screen.height - 136, width, 120), GUI.skin.box);
            GUILayout.Label(region?.Name ?? "Mar aberto");
            GUILayout.Label(waypoint == null ? "Roda: zoom  •  direito: órbita  •  meio: mover" : "Missão marcada: " + waypoint.Label);
            if (Model.SelectedPin != null)
            {
                GUILayout.Label(Model.SelectedPin.Label);
                if (TacticalMapModel.IsFastTravel(Model.SelectedPin.Kind))
                {
                    GUI.enabled = player.State.IsTravelUnlocked(Model.SelectedPin.Id);
                    if (GUILayout.Button(GUI.enabled ? "Viajar" : "Ponto ainda não ativado") && player.TryFastTravel(Model.SelectedPin.Id))
                        SetOpen(false);
                    GUI.enabled = true;
                }
                if (Model.SelectedPin.Kind == MapPinKind.Quest && GUILayout.Button("Marcar missão"))
                    Model.TrySetActiveQuest(Model.SelectedPin.Id);
            }
            GUILayout.EndArea();
        }

        private void DrawMapPins()
        {
            var me = WorldStreamingManager.ToUnity(Model.PlayerPosition);
            var playerPin = mapCamera.WorldToScreenPoint(me + Vector3.up * 18);
            if (playerPin.z > 0)
            {
                var matrix = GUI.matrix;
                var pivot = new Vector2(playerPin.x, Screen.height - playerPin.y);
                GUIUtility.RotateAroundPivot(Mathf.DeltaAngle(Model.Heading, Model.PlayerHeading), pivot);
                GUI.color = new Color(.36f, .76f, 1);
                GUI.Label(new Rect(pivot.x - 7, pivot.y - 9, 22, 22), "▲");
                GUI.color = Color.white; GUI.matrix = matrix;
            }
            foreach (var pin in Model.VisiblePins(player.State))
            {
                if (Model.Zoom > 7000 && pin.Kind != MapPinKind.Resonance && pin.Kind != MapPinKind.Quest &&
                    !(TacticalMapModel.IsFastTravel(pin.Kind) && player.State.IsTravelUnlocked(pin.Id))) continue;
                var p = WorldStreamingManager.ToUnity(pin.Position);
                p.y = Mathf.Max(WorldDatabase.WaterLevel, p.y) + 14;
                var screen = mapCamera.WorldToScreenPoint(p);
                if (screen.z < 0 || screen.x < 0 || screen.x > Screen.width || screen.y < 0 || screen.y > Screen.height - 90) continue;
                var size = Model.SelectedPin == pin ? 32 : 23;
                var rect = new Rect(screen.x - size / 2, Screen.height - screen.y - size / 2, size, size);
                var sign = pin.Kind == MapPinKind.Quest ? "!" : pin.Kind == MapPinKind.Dungeon ? "◇" :
                    TacticalMapModel.IsFastTravel(pin.Kind) ? "✦" : "•";
                if (GUI.Button(rect, new GUIContent(sign, pin.Label))) Model.TrySelect(pin.Id, player.State);
            }
        }

        private void OnDisable()
        {
            if (opened) SetOpen(false);
        }

        private void OnDestroy()
        {
            if (surface && surface.sharedMesh) Destroy(surface.sharedMesh);
            if (satellite) Destroy(satellite);
            if (surfaceMaterial) Destroy(surfaceMaterial);
            if (volumeMaterial) Destroy(volumeMaterial);
            if (volumes)
                foreach (var filter in volumes.GetComponentsInChildren<MeshFilter>(true))
                    if (filter.gameObject.name == "pyramid") Destroy(filter.sharedMesh);
        }
    }
}
