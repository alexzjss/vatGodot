using System;
using UnityEngine;
using VAT.Core.VFX;

namespace VAT.Runtime.VFX
{
    [CreateAssetMenu(menuName = "VAT/Skill VFX Profile")]
    public sealed class SkillVfxProfile : ScriptableObject
    {
        [Serializable]
        private struct Cue
        {
            [Min(0)] public float Time;
            public SkillVfxEventKind Kind;
            public VfxElement Element;
            [Min(0)] public float Duration;
            public TrailStyle Trail;
            public HitStopImpact Impact;
            public string EffectKey;

            public SkillVfxEvent ToEvent() =>
                new SkillVfxEvent(Time, Kind, Element, Duration, Trail, Impact, EffectKey);
        }

        [SerializeField] private Cue[] onActivation = Array.Empty<Cue>();
        [SerializeField] private Cue[] onConfirmedImpact = Array.Empty<Cue>();

        public SkillVfxTimeline CreateTimeline(bool confirmedImpact)
        {
            var cues = confirmedImpact ? onConfirmedImpact : onActivation;
            var events = new SkillVfxEvent[cues.Length];
            for (var i = 0; i < events.Length; i++) events[i] = cues[i].ToEvent();
            return new SkillVfxTimeline(events);
        }
    }
}
