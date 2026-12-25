using System;
using System.Collections.Generic;

namespace VAT.Core.VFX
{
    public enum SkillVfxEventKind { SpawnElement, SlashTrailStart, SlashTrailEnd, HitStop, ArenaDim, Aura }

    public readonly struct SkillVfxEvent
    {
        public SkillVfxEvent(double time, SkillVfxEventKind kind, VfxElement element = VfxElement.None,
            double duration = 0, TrailStyle trail = TrailStyle.Light, HitStopImpact impact = HitStopImpact.Light,
            string effectKey = null)
        {
            Time = VfxTime.NonNegative(time, nameof(time));
            Duration = VfxTime.NonNegative(duration, nameof(duration));
            Kind = kind;
            Element = element;
            Trail = trail;
            Impact = impact;
            EffectKey = effectKey;
        }

        public double Time { get; }
        public SkillVfxEventKind Kind { get; }
        public VfxElement Element { get; }
        public double Duration { get; }
        public TrailStyle Trail { get; }
        public HitStopImpact Impact { get; }
        public string EffectKey { get; }
    }

    public sealed class SkillVfxTimeline
    {
        private readonly List<(SkillVfxEvent Event, int Order)> events = new List<(SkillVfxEvent, int)>();
        private int next;
        private double time;

        public SkillVfxTimeline(IEnumerable<SkillVfxEvent> events)
        {
            if (events == null) throw new ArgumentNullException(nameof(events));
            foreach (var item in events) this.events.Add((item, this.events.Count));
            this.events.Sort((a, b) =>
            {
                var order = a.Event.Time.CompareTo(b.Event.Time);
                return order == 0 ? a.Order.CompareTo(b.Order) : order;
            });
        }

        public bool IsComplete => next == events.Count;

        public void Tick(double deltaSeconds, Action<SkillVfxEvent> dispatch)
        {
            VfxTime.NonNegative(deltaSeconds, nameof(deltaSeconds));
            if (dispatch == null) throw new ArgumentNullException(nameof(dispatch));
            time += deltaSeconds;
            while (!IsComplete && events[next].Event.Time <= time + 1e-9)
                dispatch(events[next++].Event);
        }
    }
}
