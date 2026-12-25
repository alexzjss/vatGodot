using UnityEngine;

namespace VAT.Runtime.UI
{
    internal static class MenuArtwork
    {
        private static Sprite ink;
        internal static Sprite Ink
        {
            get
            {
                if (ink != null) return ink;
                const int width = 192, height = 40;
                var texture = new Texture2D(width, height, TextureFormat.RGBA32, false);
                var pixels = new Color32[width * height];
                for (int y = 0; y < height; y++)
                for (int x = 0; x < width; x++)
                {
                    float u = x / (float)width, v = y / (float)height;
                    float wobble = Mathf.PerlinNoise(x * .16f, y * .27f);
                    bool inside = v > .12f + wobble * .12f - u * .10f && v < .79f + wobble * .14f &&
                        u > .035f + Mathf.Abs(v - .55f) * .13f && u < .98f - Mathf.Abs(v - .48f) * .14f;
                    pixels[y * width + x] = new Color32(255, 255, 255, inside ? (byte)255 : (byte)0);
                }
                texture.SetPixels32(pixels);
                texture.Apply(false, true);
                ink = Sprite.Create(texture, new Rect(0, 0, width, height), new Vector2(.5f, .5f));
                return ink;
            }
        }

        internal static Texture2D Atmosphere(Color accent, bool daylight)
        {
            const int width = 384, height = 216;
            var texture = new Texture2D(width, height, TextureFormat.RGB24, false) { wrapMode = TextureWrapMode.Clamp };
            var pixels = new Color[width * height];
            for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++)
            {
                float u = x / (float)width, v = y / (float)height;
                float cloud = Mathf.PerlinNoise(4.5f * u, 7 * v) * Mathf.PerlinNoise(6 + 3 * u, 9 * v);
                float halo = Mathf.Clamp01(1 - Vector2.Distance(new Vector2(u, v), new Vector2(.51f, .55f)) * 1.45f);
                var baseColor = daylight ? Color.Lerp(MenuUi.Hex("#E4CBA1"), MenuUi.Hex("#526E8D"), v) : MenuUi.Slate;
                var color = Color.Lerp(baseColor, accent, halo * (.15f + cloud * .50f));
                if (daylight)
                {
                    for (int range = 0; range < 3; range++)
                    {
                        float ridge = .39f - range * .115f + Mathf.PerlinNoise(u * (4 + range * 2), range * 4.31f) * .17f;
                        if (v < ridge) color = Color.Lerp(color, MenuUi.Hex("#263B47"), .34f + range * .19f);
                    }
                }
                else if ((x * 127 + y * 311 + x * y * 13) % 1399 < 7 && v > .13f)
                    color = Color.Lerp(color, MenuUi.Ivory, .38f + halo * .36f);
                pixels[y * width + x] = color;
            }
            texture.SetPixels(pixels);
            texture.Apply(false, true);
            return texture;
        }
    }
}
