using UnityEngine;
using VAT.Core.VFX;

namespace VAT.Runtime.VFX
{
    [DisallowMultipleComponent]
    public sealed class TransformationAuraDriver : MonoBehaviour
    {
        [SerializeField] private Renderer shell;
        [SerializeField, Range(0, 2)] private float intensity = 1.2f;
        [SerializeField, Range(0, 1)] private float pulse = .35f;
        private MaterialPropertyBlock properties;
        private float elapsed;
        private float duration;

        private static readonly int Intensity = Shader.PropertyToID("_Intensity");
        private static readonly int Pulse = Shader.PropertyToID("_Pulse");
        private static readonly int Body = Shader.PropertyToID("_BaseColor");
        private static readonly int Core = Shader.PropertyToID("_CoreColor");

        public void Configure(Renderer target) => shell = target;

        private void Awake()
        {
            properties = new MaterialPropertyBlock();
            Stop();
        }

        public void Begin(VfxElement element = VfxElement.GoldAura, float lifetime = 0)
        {
            if (!isActiveAndEnabled || shell == null) return;
            var palette = VfxPresets.For(element);
            elapsed = 0;
            duration = Mathf.Max(0, lifetime);
            shell.GetPropertyBlock(properties);
            properties.SetColor(Body, VfxPoolManager.ToUnity(palette.Body));
            properties.SetColor(Core, VfxPoolManager.ToUnity(palette.Core));
            properties.SetFloat(Pulse, pulse);
            properties.SetFloat(Intensity, 0);
            shell.SetPropertyBlock(properties);
            shell.enabled = true;
        }

        public void Stop()
        {
            if (shell != null) shell.enabled = false;
        }

        private void Update()
        {
            if (shell == null || !shell.enabled) return;
            elapsed += Time.unscaledDeltaTime;
            if (duration > 0 && elapsed >= duration) { Stop(); return; }
            var enter = Mathf.SmoothStep(0, 1, elapsed / .16f);
            var leave = duration <= 0 ? 1 : Mathf.SmoothStep(0, 1, (duration - elapsed) / .27f);
            properties.SetFloat(Intensity, intensity * enter * leave);
            shell.SetPropertyBlock(properties);
        }

        private void OnDisable() => Stop();
    }
}
