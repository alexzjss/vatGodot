using System;

namespace VAT.Core.VFX
{
    public enum HitStopImpact { Light, Heavy, Special, Ultimate, Parry }

    public sealed class HitStopClock
    {
        private static readonly double[] Durations = { .045, .078, .105, .145, .085 };
        private static readonly float[] Scales = { .45f, .23f, .14f, .06f, .18f };
        private readonly double[] remaining = new double[Durations.Length];

        public float TimeScale { get; private set; } = 1;
        public bool IsActive => TimeScale < 1;

        public void Trigger(HitStopImpact impact)
        {
            var index = (int)impact;
            if ((uint)index >= (uint)remaining.Length) throw new ArgumentOutOfRangeException(nameof(impact));
            remaining[index] = Durations[index];
            TimeScale = Math.Min(TimeScale, Scales[index]);
        }

        public void Tick(double deltaSeconds)
        {
            VfxTime.NonNegative(deltaSeconds, nameof(deltaSeconds));
            TimeScale = 1;
            for (var i = 0; i < remaining.Length; i++)
            {
                remaining[i] = Math.Max(0, remaining[i] - deltaSeconds);
                if (remaining[i] > 1e-9) TimeScale = Math.Min(TimeScale, Scales[i]);
            }
        }

        public void Reset()
        {
            Array.Clear(remaining, 0, remaining.Length);
            TimeScale = 1;
        }
    }
}
