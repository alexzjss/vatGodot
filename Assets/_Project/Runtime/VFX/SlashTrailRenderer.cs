using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using VAT.Core.VFX;
using SampleVector = System.Numerics.Vector3;

namespace VAT.Runtime.VFX
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
    public sealed class SlashTrailRenderer : MonoBehaviour
    {
        [SerializeField] private Transform bladeRoot;
        [SerializeField] private Transform bladeTip;
        [SerializeField] private Material trailMaterial;
        [SerializeField, Min(.1f)] private float maxSampleDistance = 2.4f;
        [SerializeField, Range(1, 6)] private int subdivisions = 3;
        private readonly SlashTrailBuffer buffer = new SlashTrailBuffer();
        private readonly List<Vector3> vertices = new List<Vector3>(192);
        private readonly List<Vector2> uvs = new List<Vector2>(192);
        private readonly List<Color> colors = new List<Color>(192);
        private readonly List<int> indices = new List<int>(576);
        private MaterialPropertyBlock properties;
        private Mesh mesh;
        private MeshRenderer ribbon;
        private bool emitting;

        private static readonly int Paint = Shader.PropertyToID("_Paint");
        private static readonly int Body = Shader.PropertyToID("_BaseColor");
        private static readonly int Core = Shader.PropertyToID("_CoreColor");

        public void Configure(Transform root, Transform tip, Material material)
        {
            bladeRoot = root;
            bladeTip = tip;
            trailMaterial = material;
            if (ribbon != null) ribbon.sharedMaterial = material;
        }

        private void Awake()
        {
            properties = new MaterialPropertyBlock();
            mesh = new Mesh { name = "VAT Slash Ribbon" };
            mesh.MarkDynamic();
            GetComponent<MeshFilter>().sharedMesh = mesh;
            ribbon = GetComponent<MeshRenderer>();
            if (trailMaterial != null) ribbon.sharedMaterial = trailMaterial;
            ribbon.shadowCastingMode = ShadowCastingMode.Off;
            ribbon.receiveShadows = false;
            ribbon.enabled = false;
        }

        public void Begin(TrailStyle style, VfxElement element = VfxElement.None)
        {
            if (!isActiveAndEnabled) return;
            buffer.SetStyle(style);
            var palette = VfxPresets.For(element);
            ribbon.GetPropertyBlock(properties);
            properties.SetFloat(Paint, style == TrailStyle.Light ? 0 : style == TrailStyle.HeavyPainted ? .82f : 1);
            properties.SetColor(Body, VfxPoolManager.ToUnity(palette.Body));
            properties.SetColor(Core, VfxPoolManager.ToUnity(palette.Core));
            ribbon.SetPropertyBlock(properties);
            emitting = true;
            Capture();
        }

        public void End() => emitting = false;

        private void LateUpdate()
        {
            buffer.Tick(Time.deltaTime);
            if (emitting) Capture();
            ribbon.enabled = buffer.Count > 1;
            if (ribbon.enabled) Rebuild();
        }

        private void Capture()
        {
            if (bladeRoot == null || bladeTip == null) return;
            var root = bladeRoot.position;
            var tip = bladeTip.position;
            if ((tip - root).sqrMagnitude < .000001f) return;

            if (buffer.Count > 0)
            {
                var last = buffer[buffer.Count - 1];
                var travel = Mathf.Max((root - ToUnity(last.Root)).sqrMagnitude, (tip - ToUnity(last.Tip)).sqrMagnitude);
                if (travel < .000025f) return;
                if (travel > maxSampleDistance * maxSampleDistance) buffer.Clear();
            }
            buffer.AddSample(new SampleVector(root.x, root.y, root.z), new SampleVector(tip.x, tip.y, tip.z));
        }

        private void Rebuild()
        {
            vertices.Clear();
            uvs.Clear();
            colors.Clear();
            indices.Clear();
            var worldToLocal = transform.worldToLocalMatrix;
            var segments = Mathf.Max(1, subdivisions);
            for (var i = 0; i < buffer.Count - 1; i++)
            {
                var before = buffer[Mathf.Max(0, i - 1)];
                var from = buffer[i];
                var to = buffer[i + 1];
                var after = buffer[Mathf.Min(buffer.Count - 1, i + 2)];
                for (var j = 0; j < segments; j++)
                {
                    var t = (float)j / segments;
                    var root = Curve(ToUnity(before.Root), ToUnity(from.Root), ToUnity(to.Root), ToUnity(after.Root), t);
                    var a = ToUnity(from.Tip - from.Root);
                    var b = ToUnity(to.Tip - to.Root);
                    var span = Vector3.Slerp(a, b, t);
                    AddSection(worldToLocal, root, root + span,
                        Mathf.Lerp(buffer.GetNormalizedAge(i), buffer.GetNormalizedAge(i + 1), t),
                        (i + t) / (buffer.Count - 1));
                }
            }
            var newest = buffer[buffer.Count - 1];
            AddSection(worldToLocal, ToUnity(newest.Root), ToUnity(newest.Tip), buffer.GetNormalizedAge(buffer.Count - 1), 1);
            mesh.Clear();
            mesh.SetVertices(vertices);
            mesh.SetUVs(0, uvs);
            mesh.SetColors(colors);
            mesh.SetTriangles(indices, 0);
        }

        private void AddSection(Matrix4x4 matrix, Vector3 root, Vector3 tip, float age, float along)
        {
            var i = vertices.Count;
            var width = buffer.Width * Mathf.Lerp(1, .34f, age);
            vertices.Add(matrix.MultiplyPoint3x4(Vector3.Lerp(tip, root, width)));
            vertices.Add(matrix.MultiplyPoint3x4(tip));
            uvs.Add(new Vector2(along, 0));
            uvs.Add(new Vector2(along, 1));
            var opacity = Mathf.Pow(1 - age, 1.35f) * (buffer.Style == TrailStyle.Light ? .5f : 1f);
            colors.Add(new Color(1, 1, 1, opacity));
            colors.Add(new Color(1, 1, 1, opacity));
            if (i < 2) return;
            indices.Add(i - 2); indices.Add(i - 1); indices.Add(i);
            indices.Add(i - 1); indices.Add(i + 1); indices.Add(i);
        }

        private static Vector3 Curve(Vector3 a, Vector3 b, Vector3 c, Vector3 d, float t) =>
            .5f * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * (t * t)
                + (3 * b - a - 3 * c + d) * (t * t * t));

        private static Vector3 ToUnity(SampleVector v) => new Vector3(v.X, v.Y, v.Z);

        private void OnDisable()
        {
            End();
            buffer.Clear();
            if (ribbon != null) ribbon.enabled = false;
        }

        private void OnDestroy()
        {
            if (mesh != null) Destroy(mesh);
        }
    }
}
