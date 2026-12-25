using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;
using VAT.Core.UI;

namespace VAT.Runtime.UI
{
    public sealed class StencilIconView : IDisposable
    {
        private readonly StencilIconRegistry registry;
        private readonly Dictionary<(string, bool, bool), Texture2D> textures = new Dictionary<(string, bool, bool), Texture2D>();

        public StencilIconView(StencilIconRegistry registry) => this.registry = registry ?? throw new ArgumentNullException(nameof(registry));

        public bool Show(RawImage target, string key, bool selected, bool silhouette = false)
        {
            var icon = registry.Find(key);
            target.enabled = icon != null;
            target.texture = icon == null ? null : Texture(icon, selected, silhouette);
            return target.enabled;
        }

        private Texture2D Texture(StencilIcon icon, bool selected, bool silhouette)
        {
            if (textures.TryGetValue((icon.Key, selected, silhouette), out var texture)) return texture;
            const int size = StencilIcon.Size;
            texture = new Texture2D(size, size, TextureFormat.RGBA32, false)
                { filterMode = FilterMode.Point, wrapMode = TextureWrapMode.Clamp };
            var pixels = new Color32[size * size];
            for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++)
            {
                float radius = new Vector2(x - 15.5f, y - 15.5f).magnitude;
                bool drawn = icon.IsBlack(x, y);
                bool medal = drawn || radius > 14f || (radius > 13.1f && radius < 13.7f && (x + 2 * y) % 7 == 0);
                byte ink = silhouette || (medal ^ selected) ? (byte)0 : (byte)255;
                bool opaque = silhouette ? drawn : radius <= 15.5f;
                pixels[(size - 1 - y) * size + x] = new Color32(ink, ink, ink, opaque ? (byte)255 : (byte)0);
            }
            texture.SetPixels32(pixels);
            texture.Apply(false, true);
            textures.Add((icon.Key, selected, silhouette), texture);
            return texture;
        }

        public void Dispose()
        {
            foreach (var texture in textures.Values) UnityEngine.Object.Destroy(texture);
            textures.Clear();
        }
    }
}
