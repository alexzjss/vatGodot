using UnityEngine;
using VAT.Core.VFX;

namespace VAT.Runtime.VFX
{
    [DisallowMultipleComponent]
    public sealed class SkillVfxDirector : MonoBehaviour
    {
        [SerializeField] private VfxPoolManager pool;
        [SerializeField] private SlashTrailRenderer trail;
        [SerializeField] private HitStopDriver hitStop;
        [SerializeField] private ArenaDimmerDriver dimmer;
        [SerializeField] private TransformationAuraDriver aura;
        [SerializeField] private Transform origin;
        [SerializeField] private VfxElement fighterElement = VfxElement.Lightning;
        private SkillVfxTimeline activation;
        private SkillVfxTimeline impact;
        private Vector3 impactPosition;
        private Quaternion impactRotation;

        public void Configure(VfxPoolManager effects, SlashTrailRenderer ribbon, HitStopDriver freeze,
            ArenaDimmerDriver arena, TransformationAuraDriver shell, Transform emissionPoint, VfxElement element)
        {
            pool = effects;
            trail = ribbon;
            hitStop = freeze;
            dimmer = arena;
            aura = shell;
            origin = emissionPoint;
            fighterElement = element;
        }

        public void Play(HitStopImpact kind, SkillVfxProfile profile = null)
        {
            if (!isActiveAndEnabled) return;
            CancelActivation();
            activation = profile != null ? profile.CreateTimeline(false) : DefaultActivation(kind);
            activation.Tick(0, DispatchActivation);
        }

        public void ConfirmImpact(HitStopImpact kind, Vector3 position, SkillVfxProfile profile = null)
        {
            if (!isActiveAndEnabled) return;
            impactPosition = position;
            impactRotation = transform.rotation;
            impact = profile != null ? profile.CreateTimeline(true) : DefaultImpact(kind);
            impact.Tick(0, DispatchImpact);
        }

        public void CancelActivation()
        {
            activation = null;
            if (trail != null) trail.End();
        }

        public void SkipCloseUp()
        {
            if (dimmer != null) dimmer.SkipCloseUp();
        }

        private SkillVfxTimeline DefaultActivation(HitStopImpact kind)
        {
            var style = kind == HitStopImpact.Light ? TrailStyle.Light : kind == HitStopImpact.Heavy
                ? TrailStyle.HeavyPainted : TrailStyle.SpecialPainted;
            var color = kind == HitStopImpact.Light || kind == HitStopImpact.Heavy ? VfxElement.None : fighterElement;
            var start = new SkillVfxEvent(0, SkillVfxEventKind.SlashTrailStart, color, trail: style);
            var end = new SkillVfxEvent(kind == HitStopImpact.Light ? .18 : .34, SkillVfxEventKind.SlashTrailEnd);
            if (kind != HitStopImpact.Ultimate) return new SkillVfxTimeline(new[] { start, end });

            return new SkillVfxTimeline(new[]
            {
                start, end,
                new SkillVfxEvent(0, SkillVfxEventKind.ArenaDim, fighterElement),
                new SkillVfxEvent(.05, SkillVfxEventKind.Aura,
                    fighterElement == VfxElement.Dark ? VfxElement.Dark : VfxElement.GoldAura, 1.15)
            });
        }

        private SkillVfxTimeline DefaultImpact(HitStopImpact kind)
        {
            var stop = new SkillVfxEvent(0, SkillVfxEventKind.HitStop, impact: kind);
            var element = kind == HitStopImpact.Ultimate || kind == HitStopImpact.Special ? fighterElement : VfxElement.Smoke;
            var burst = new SkillVfxEvent(0, SkillVfxEventKind.SpawnElement, element);
            return new SkillVfxTimeline(new[] { stop, burst });
        }

        private void Update()
        {
            activation?.Tick(Time.deltaTime, DispatchActivation);
            if (activation?.IsComplete == true) activation = null;
            impact?.Tick(Time.unscaledDeltaTime, DispatchImpact);
            if (impact?.IsComplete == true) impact = null;
        }

        private void DispatchActivation(SkillVfxEvent cue)
        {
            var source = origin == null ? transform : origin;
            Dispatch(cue, source.position, source.rotation);
        }

        private void DispatchImpact(SkillVfxEvent cue) => Dispatch(cue, impactPosition, impactRotation);

        private void Dispatch(SkillVfxEvent cue, Vector3 position, Quaternion rotation)
        {
            switch (cue.Kind)
            {
                case SkillVfxEventKind.SpawnElement:
                    if (pool != null)
                        pool.Spawn(string.IsNullOrEmpty(cue.EffectKey) ? cue.Element.ToString() : cue.EffectKey,
                            position, rotation, (float)cue.Duration, cue.Element);
                    break;
                case SkillVfxEventKind.SlashTrailStart:
                    if (trail != null) trail.Begin(cue.Trail, cue.Element);
                    break;
                case SkillVfxEventKind.SlashTrailEnd:
                    if (trail != null) trail.End();
                    break;
                case SkillVfxEventKind.HitStop:
                    if (hitStop != null) hitStop.Trigger(cue.Impact);
                    break;
                case SkillVfxEventKind.ArenaDim:
                    if (dimmer != null)
                    {
                        if (cue.Element == VfxElement.None) dimmer.Trigger();
                        else
                        {
                            var color = VfxPresets.For(cue.Element).Body;
                            dimmer.Trigger(new Color(color.R * .055f, color.G * .055f, color.B * .055f, 1));
                        }
                    }
                    break;
                case SkillVfxEventKind.Aura:
                    if (aura != null) aura.Begin(cue.Element == VfxElement.None ? VfxElement.GoldAura : cue.Element, (float)cue.Duration);
                    break;
            }
        }

        private void OnDisable()
        {
            CancelActivation();
            impact = null;
            if (aura != null) aura.Stop();
        }
    }
}
