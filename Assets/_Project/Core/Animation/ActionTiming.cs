using System;

namespace VAT.Core.Animation
{
    public enum ActionInput { None, Light, Heavy, Dash, Dodge }

    public sealed class ActionTiming
    {
        public const float BufferSeconds = .18f;
        public const float ImpactPhase = .32f;
        public const float DashCancelPhase = .48f;
        public const float LinkPhase = .58f;

        private ActionInput buffered;
        private float bufferRemaining;
        private float duration;
        private bool impactPending;

        public float Elapsed { get; private set; }
        public bool Active => duration > 0 && Elapsed < duration;
        public float Phase => duration > 0 ? Elapsed / duration : 0;

        public void Begin(float seconds, bool hasImpact)
        {
            duration = Math.Max(0f, seconds);
            Elapsed = 0;
            impactPending = hasImpact && duration > 0;
        }

        public bool Tick(float seconds)
        {
            var delta = Math.Max(0f, seconds);
            Elapsed = Math.Min(Elapsed + delta, duration);
            bufferRemaining -= delta;
            if (bufferRemaining < 0) buffered = ActionInput.None;
            if (!impactPending || Phase < ImpactPhase) return false;
            impactPending = false;
            return true;
        }

        public bool CanCancel(ActionInput action) => action switch
        {
            ActionInput.Dash or ActionInput.Dodge => Phase >= DashCancelPhase,
            ActionInput.Light or ActionInput.Heavy => Phase >= LinkPhase,
            _ => false
        };

        public void Buffer(ActionInput action)
        {
            buffered = action;
            bufferRemaining = BufferSeconds;
        }

        public ActionInput Peek() => buffered;

        public void ClearBuffer() => buffered = ActionInput.None;

        public void Reset()
        {
            Begin(0, false);
            ClearBuffer();
        }
    }
}
