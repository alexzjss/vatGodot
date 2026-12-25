using System;

namespace VAT.Core.VFX
{
    public enum ArenaDimmerPhase { Inactive, FadeIn, Hold, FadeOut }

    public sealed class ArenaDimmerController
    {
        private readonly double fadeIn;
        private readonly double hold;
        private readonly double fadeOut;
        private double time;
        private float releaseIntensity = 1;

        public ArenaDimmerController(double fadeIn = .18, double hold = .72, double fadeOut = .30)
        {
            this.fadeIn = VfxTime.NonNegative(fadeIn, nameof(fadeIn));
            this.hold = VfxTime.NonNegative(hold, nameof(hold));
            this.fadeOut = VfxTime.NonNegative(fadeOut, nameof(fadeOut));
            if (fadeIn == 0 || fadeOut == 0 || double.IsInfinity(fadeIn + hold + fadeOut))
                throw new ArgumentException("Both fades must have a positive, finite length.");
        }

        public double Duration => fadeIn + hold + fadeOut;
        public ArenaDimmerPhase Phase { get; private set; }
        public float Intensity { get; private set; }

        public void Trigger()
        {
            time = 0;
            releaseIntensity = 1;
            Intensity = 0;
            Phase = ArenaDimmerPhase.FadeIn;
        }

        public void Tick(double deltaSeconds)
        {
            VfxTime.NonNegative(deltaSeconds, nameof(deltaSeconds));
            if (Phase == ArenaDimmerPhase.Inactive) return;
            time += deltaSeconds;
            if (time >= Duration - 1e-9)
            {
                Reset();
            }
            else if (time >= fadeIn + hold - 1e-9)
            {
                Phase = ArenaDimmerPhase.FadeOut;
                Intensity = releaseIntensity * (1 - Ease((time - fadeIn - hold) / fadeOut));
            }
            else if (time >= fadeIn - 1e-9)
            {
                Phase = ArenaDimmerPhase.Hold;
                Intensity = 1;
            }
            else
            {
                Intensity = Ease(time / fadeIn);
            }
        }

        public void SkipCloseUp()
        {
            if (Phase != ArenaDimmerPhase.FadeIn && Phase != ArenaDimmerPhase.Hold) return;
            if (Intensity == 0) { Reset(); return; }
            releaseIntensity = Intensity;
            time = fadeIn + hold;
            Phase = ArenaDimmerPhase.FadeOut;
        }

        public void Reset()
        {
            time = 0;
            Intensity = 0;
            Phase = ArenaDimmerPhase.Inactive;
        }

        private static float Ease(double value)
        {
            var t = Math.Max(0, Math.Min(1, value));
            return (float)(t * t * (3 - 2 * t));
        }
    }
}
