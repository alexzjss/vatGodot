using UnityEngine;
using VAT.Core.VFX;

namespace VAT.Runtime.VFX
{
    [DisallowMultipleComponent]
    [DefaultExecutionOrder(-100)]
    public sealed class HitStopDriver : MonoBehaviour
    {
        private static HitStopDriver owner;
        private readonly HitStopClock clock = new HitStopClock();
        private float baseScale;
        private float baseFixedStep;
        private float lastScale;
        private float lastFixedStep;

        public void Trigger(HitStopImpact impact)
        {
            if (!isActiveAndEnabled) return;
            if (owner != null && owner != this)
            {
                owner.Trigger(impact);
                return;
            }

            if (owner == this && (Time.timeScale != lastScale || Time.fixedDeltaTime != lastFixedStep)) Restore();
            if (owner == null)
            {
                if (Time.timeScale <= 0) return;
                clock.Trigger(impact);
                baseScale = lastScale = Time.timeScale;
                baseFixedStep = lastFixedStep = Time.fixedDeltaTime;
                owner = this;
            }
            else clock.Trigger(impact);
            Apply();
        }

        private void Update()
        {
            if (owner != this) return;
            clock.Tick(Time.unscaledDeltaTime);
            if (!clock.IsActive) Restore();
            else if (Time.timeScale != lastScale || Time.fixedDeltaTime != lastFixedStep) Restore();
            else Apply();
        }

        private void Apply()
        {
            Time.timeScale = lastScale = baseScale * clock.TimeScale;
            Time.fixedDeltaTime = lastFixedStep = baseFixedStep * clock.TimeScale;
        }

        private void Restore()
        {
            clock.Reset();
            if (owner != this) return;
            if (Time.timeScale == lastScale) Time.timeScale = baseScale;
            if (Time.fixedDeltaTime == lastFixedStep) Time.fixedDeltaTime = baseFixedStep;
            owner = null;
        }

        private void OnDisable() => Restore();
        private void OnDestroy() => Restore();
    }
}
