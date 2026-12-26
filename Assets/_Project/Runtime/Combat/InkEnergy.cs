using System;
using UnityEngine;
using UnityEngine.Rendering;

namespace VAT.Runtime.Combat
{
    internal sealed class InkEnergy : IDisposable
    {
        internal static readonly Color Ink = new(.034f, .065f, .12f);
        internal static readonly Color Azure = new(.12f, .56f, .79f);
        internal static readonly Color Ice = new(.42f, .93f, 1f);
        internal static readonly Color White = new(.95f, 1f, 1f);
        internal static readonly Color Gold = new(1f, .57f, .14f);

        private readonly GameObject actor;
        private readonly Mesh mesh;
        private readonly Vector3[] vertices;
        private readonly Color[] colors;
        private readonly int samples;

        private readonly Color body, accent;

        internal InkEnergy(Transform parent, Material material, int samples, string name,
            Color? body = null, Color? accent = null)
        {
            this.samples = samples;
            this.body = body ?? Azure;
            this.accent = accent ?? Ice;
            actor = new GameObject(name);
            actor.transform.SetParent(parent, false);
            mesh = new Mesh { name = name };
            mesh.MarkDynamic();
            actor.AddComponent<MeshFilter>().sharedMesh = mesh;
            var renderer = actor.AddComponent<MeshRenderer>();
            renderer.sharedMaterial = material;
            renderer.shadowCastingMode = ShadowCastingMode.Off;
            renderer.receiveShadows = false;
            vertices = new Vector3[samples * 8];
            colors = new Color[vertices.Length];
            var indices = new int[(samples - 1) * 4 * 6];
            for (int layer = 0; layer < 4; layer++)
            for (int i = 0; i < samples - 1; i++)
            {
                var at = (layer * (samples - 1) + i) * 6;
                int left = (layer * samples + i) * 2;
                indices[at] = left;
                indices[at + 1] = left + 1;
                indices[at + 2] = left + 2;
                indices[at + 3] = left + 1;
                indices[at + 4] = left + 3;
                indices[at + 5] = left + 2;
            }
            mesh.vertices = vertices;
            mesh.triangles = indices;
        }

        internal void Paint(Func<float, Vector3> point, Func<float, float> width, float age, float opacity,
            bool ember = false, bool black = false, Vector3? planeNormal = null)
        {
            var camera = Camera.main;
            var facing = camera == null ? Vector3.forward : -camera.transform.forward;
            float step = 1f / (samples - 1);
            var local = actor.transform.worldToLocalMatrix;
            for (int i = 0; i < samples; i++)
            {
                float t = step * i;
                var center = point(t);
                var tangent = point(Mathf.Min(1, t + step)) - point(Mathf.Max(0, t - step));
                var edge = Vector3.Cross(tangent, planeNormal ?? facing).normalized;
                if (edge == Vector3.zero) edge = Vector3.Cross(tangent, Vector3.up).normalized;
                float tooth = .74f + .26f * Mathf.Sin(t * 192 + age * 27) * Mathf.Cos(t * 61 - age * 15);
                float size = width(t);
                for (int layer = 0; layer < 4; layer++)
                {
                    int index = (layer * samples + i) * 2;
                    float band = layer == 0 ? 1.13f : layer == 1 ? tooth : layer == 2 ? .61f : .28f;
                    float bias = layer > 1 ? size * (.07f + .12f * Mathf.Sin(t * 43 + layer)) : 0;
                    var shift = (planeNormal ?? facing) * layer * .0015f;
                    vertices[index] = local.MultiplyPoint3x4(center + edge * (size * band + bias) + shift);
                    vertices[index + 1] = local.MultiplyPoint3x4(center - edge * (size * band * .78f - bias) + shift);
                    Color color = black || layer == 0 ? Ink : layer == 3 ? White : ember ? Gold : layer == 1 ? body : accent;
                    color.a = opacity;
                    colors[index] = colors[index + 1] = color;
                }
            }
            mesh.vertices = vertices;
            mesh.colors = colors;
            mesh.RecalculateBounds();
        }

        internal void Dispose()
        {
            UnityEngine.Object.Destroy(mesh);
            UnityEngine.Object.Destroy(actor);
        }

        void IDisposable.Dispose() => Dispose();
    }
}
