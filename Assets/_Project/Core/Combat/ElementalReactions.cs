using System;

namespace VAT.Core.Combat
{
    public enum ElementType { None, Thunder, Fire, Wind, Shadow, Light }
    public enum ElementalReaction { None, Overload, Swirl, Eclipse }

    public readonly struct CombatFeedbackEvent
    {
        public CombatFeedbackEvent(ElementType element, ElementalReaction reaction, float damageMultiplier,
            float hitstopSeconds, float impactIntensity)
        {
            Element = element;
            Reaction = reaction;
            DamageMultiplier = damageMultiplier;
            HitstopSeconds = hitstopSeconds;
            ImpactIntensity = impactIntensity;
        }

        public ElementType Element { get; }
        public ElementalReaction Reaction { get; }
        public float DamageMultiplier { get; }
        public float HitstopSeconds { get; }
        public float ImpactIntensity { get; }
    }

    public sealed class ElementalReactions
    {
        private const float AuraSeconds = 5;
        private float remaining;
        public ElementType LastElement { get; private set; }

        public void Tick(float seconds)
        {
            DifficultyTuning.CheckAmount(seconds, nameof(seconds));
            remaining = Math.Max(0, remaining - seconds);
            if (remaining == 0) LastElement = ElementType.None;
        }

        public CombatFeedbackEvent Preview(ElementType element)
        {
            var first = LastElement;
            if (Pair(first, element, ElementType.Fire, ElementType.Thunder))
                return new CombatFeedbackEvent(element, ElementalReaction.Overload, 1.5f, 0.09f, 1f);
            if (first == ElementType.Wind && IsSwirlable(element) || element == ElementType.Wind && IsSwirlable(first))
                return new CombatFeedbackEvent(element, ElementalReaction.Swirl, 1.25f, 0.05f, 0.65f);
            if (Pair(first, element, ElementType.Shadow, ElementType.Light))
                return new CombatFeedbackEvent(element, ElementalReaction.Eclipse, 1.4f, 0.08f, 0.85f);
            return new CombatFeedbackEvent(element, ElementalReaction.None, 1f, 0.025f, 0.35f);
        }

        public CombatFeedbackEvent Apply(ElementType element)
        {
            var feedback = Preview(element);
            if (element == ElementType.None) return feedback;
            LastElement = feedback.Reaction == ElementalReaction.None ? element : ElementType.None;
            remaining = LastElement == ElementType.None ? 0 : AuraSeconds;
            return feedback;
        }

        private static bool Pair(ElementType a, ElementType b, ElementType x, ElementType y) =>
            a == x && b == y || a == y && b == x;

        private static bool IsSwirlable(ElementType element) =>
            element == ElementType.Fire || element == ElementType.Thunder || element == ElementType.Shadow;
    }
}
