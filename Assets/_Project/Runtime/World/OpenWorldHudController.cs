using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.World;

namespace VAT.Runtime.World
{
    public sealed class OpenWorldHudController : MonoBehaviour
    {
        [SerializeField] private OpenWorldPlayerController player;
        private const float Radius = 105;
        private const int MapSize = 80;
        private OpenWorldHudState hud;
        private Texture2D relief;
        private readonly Color32[] pixels = new Color32[MapSize * MapSize];
        private Vector2 center;
        private GUIStyle label;
        private static readonly Color Ink = new Color(.08f, .14f, .15f, .85f);
        private static readonly Color Gold = new Color(.97f, .82f, .49f);

        public void Configure(OpenWorldPlayerController explorer) => player = explorer;

        private void Update()
        {
            if (!player || player.IsMapOpen || player.Map.Database == null) return;
            hud ??= new OpenWorldHudState(player.Map, player.State);
            if (Keyboard.current?.vKey.wasPressedThisFrame == true) hud.Navigate();
            var pos = player.Map.PlayerPosition;
            var current = new Vector2(pos.X, pos.Z);
            if (relief && (current - center).sqrMagnitude < 4) return;
            center = current;
            if (!relief) relief = new Texture2D(MapSize, MapSize, TextureFormat.RGBA32, false) { wrapMode = TextureWrapMode.Clamp };
            for (var y = 0; y < MapSize; y++)
            for (var x = 0; x < MapSize; x++)
            {
                var uv = new Vector2((x + .5f) / MapSize, (y + .5f) / MapSize) * 2 - Vector2.one;
                var d = uv.magnitude;
                if (d > 1) { pixels[y * MapSize + x] = new Color32(); continue; }
                var px = current.x + uv.x * Radius;
                var pz = current.y + uv.y * Radius;
                var h = player.Map.Elevation(px, pz);
                var grade = h - player.Map.Elevation(px - 3, pz - 3);
                var color = h < WorldDatabase.WaterLevel ? new Color(.19f, .34f, .4f) :
                    Color.Lerp(new Color(.27f, .36f, .25f), new Color(.65f, .61f, .43f), Mathf.InverseLerp(12, 150, h));
                color *= 1 + Mathf.Clamp(grade * .045f, -.35f, .35f);
                if (d > .96f) color = Gold;
                color.a = Mathf.Clamp01((1 - d) * MapSize);
                pixels[y * MapSize + x] = color;
            }
            relief.SetPixels32(pixels);
            relief.Apply(false);
        }

        private void OnGUI()
        {
            if (hud == null || !player || player.IsMapOpen || !relief) return;
            label ??= new GUIStyle(GUI.skin.label) { fontSize = 14, fontStyle = FontStyle.Bold };
            var diameter = Mathf.Min(154, Screen.width * .27f, Screen.height * .31f);
            var map = new Rect(22, 22, diameter, diameter);
            GUI.DrawTexture(map, relief);
            var pos = player.Map.PlayerPosition;
            foreach (var item in hud.NearbyPins(Radius))
            {
                var offset = new Vector2(item.Offset.X + pos.X - center.x, item.Offset.Y + pos.Z - center.y);
                if (offset.sqrMagnitude >= Radius * Radius * .9f) continue;
                var p = map.center + new Vector2(offset.x, -offset.y) * (diameter / (2 * Radius));
                var active = item.Pin == player.Map.ActiveQuestWaypoint;
                Fill(new Rect(p.x - 2, p.y - 2, active ? 7 : 4, active ? 7 : 4), active ? Gold : new Color(.85f, .9f, .82f));
            }
            var pivot = map.center + new Vector2(pos.X - center.x, center.y - pos.Z) * (diameter / (2 * Radius));
            var matrix = GUI.matrix;
            GUIUtility.RotateAroundPivot(player.Map.PlayerHeading, pivot);
            Text(new Rect(pivot.x - 7, pivot.y - 11, 22, 22), "▲", Color.white);
            GUI.matrix = matrix;
            Text(new Rect(map.center.x - 6, 6, 18, 22), "N", Color.white);

            var wide = Mathf.Min(300, Screen.width * .55f);
            var quest = new Rect(22, map.yMax + 12, wide, 46);
            Fill(quest, Ink);
            Text(new Rect(quest.x + 8, quest.y + 1, wide - 16, 22), hud.QuestLabel ?? "Nenhuma missão rastreada", Gold);
            var hint = hud.QuestDistance is float distance ? $"[V] Parar de rastrear   ·   {distance:0} m" : "[V] Navegar até a missão mais próxima";
            Text(new Rect(quest.x + 8, quest.y + 21, wide - 16, 23), hint, Color.white);

            for (var i = 0; i < OpenWorldHudState.Party.Count; i++)
            {
                var active = hud.ActiveSlot == i + 1;
                var slot = new Rect(Screen.width - 144, Screen.height * .37f + i * 32, 122, 27);
                Fill(slot, Ink);
                if (active) Fill(new Rect(slot.x, slot.y, 3, slot.height), Gold);
                Text(new Rect(slot.x + 9, slot.y + 2, 110, 24), $"{i + 1}   {OpenWorldHudState.Party[i]}", active ? Gold : Color.white);
            }

            var bar = new Rect(Screen.width * .5f - 92, Screen.height - 32, 184, 7);
            Fill(bar, Ink);
            Fill(new Rect(bar.x, bar.y, bar.width * player.State.Stamina / OpenWorldState.MaxStamina, bar.height), Gold);
            var status = player.State.Mode switch
            {
                TravelMode.Climb => "Escalando",
                TravelMode.Glide => "Planando",
                TravelMode.Swim => "Nadando",
                TravelMode.Horse => "Montado",
                TravelMode.Sprint => "Correndo",
                _ => player.State.StaminaExhausted ? "Sem fôlego" : "Fôlego"
            };
            Text(new Rect(bar.x + 5, bar.y - 24, 175, 22), status, Color.white);
        }

        private void Text(Rect rect, string value, Color color)
        {
            label.normal.textColor = color;
            GUI.Label(rect, value, label);
        }

        private static void Fill(Rect rect, Color color)
        {
            var before = GUI.color;
            GUI.color = color;
            GUI.DrawTexture(rect, Texture2D.whiteTexture);
            GUI.color = before;
        }

        private void OnDestroy()
        {
            if (relief) Destroy(relief);
        }
    }
}
