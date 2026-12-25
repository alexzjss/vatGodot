using UnityEngine;
using UnityEngine.Rendering;
using VAT.Core.VFX;

namespace VAT.Runtime.VFX
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(Camera))]
    [DefaultExecutionOrder(1000)]
    public sealed class ArenaDimmerDriver : MonoBehaviour
    {
        [SerializeField] private Material dimmerMaterial;
        [SerializeField] private Color tint = new Color(.018f, .026f, .064f, 1);
        [SerializeField, Range(0, 1)] private float strength = .85f;

        private readonly ArenaDimmerController controller = new ArenaDimmerController();
        private readonly Vector3[] vertices = new Vector3[4];
        private MaterialPropertyBlock properties;
        private Camera view;
        private Mesh quad;
        private MeshRenderer overlay;

        private static readonly int DimIntensity = Shader.PropertyToID("_DimIntensity");
        private static readonly int TintColor = Shader.PropertyToID("_TintColor");

        public void Configure(Material material) => dimmerMaterial = material;

        private void Awake()
        {
            properties = new MaterialPropertyBlock();
            view = GetComponent<Camera>();
            if (dimmerMaterial == null) return;

            var screen = new GameObject("VAT Arena Vignette");
            screen.layer = gameObject.layer;
            screen.transform.SetParent(transform, false);
            quad = new Mesh { name = "VAT Arena Vignette" };
            quad.MarkDynamic();
            quad.vertices = vertices;
            quad.uv = new[] { Vector2.zero, Vector2.right, Vector2.up, Vector2.one };
            quad.triangles = new[] { 0, 2, 1, 1, 2, 3 };
            screen.AddComponent<MeshFilter>().sharedMesh = quad;
            overlay = screen.AddComponent<MeshRenderer>();
            overlay.sharedMaterial = dimmerMaterial;
            overlay.shadowCastingMode = ShadowCastingMode.Off;
            overlay.receiveShadows = false;
            overlay.allowOcclusionWhenDynamic = false;
            overlay.enabled = false;
        }

        public void Trigger() => Trigger(tint);

        public void Trigger(Color effectTint)
        {
            if (!isActiveAndEnabled || overlay == null) return;
            properties.SetColor(TintColor, effectTint);
            controller.Trigger();
        }

        public void SkipCloseUp() => controller.SkipCloseUp();

        private void LateUpdate()
        {
            if (overlay == null) return;
            controller.Tick(Time.unscaledDeltaTime);
            overlay.enabled = controller.Intensity > 0;
            if (!overlay.enabled) return;

            var depth = view.nearClipPlane + .04f;
            for (var i = 0; i < vertices.Length; i++)
            {
                var corner = new Vector3(i & 1, i >> 1, depth);
                vertices[i] = transform.InverseTransformPoint(view.ViewportToWorldPoint(corner));
            }
            quad.vertices = vertices;
            quad.RecalculateBounds();
            properties.SetFloat(DimIntensity, controller.Intensity * strength);
            overlay.SetPropertyBlock(properties);
        }

        private void OnDisable()
        {
            controller.Reset();
            if (overlay != null) overlay.enabled = false;
        }

        private void OnDestroy()
        {
            if (overlay != null) Destroy(overlay.gameObject);
            if (quad != null) Destroy(quad);
        }
    }
}
