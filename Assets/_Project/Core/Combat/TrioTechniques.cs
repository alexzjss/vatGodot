using System;

namespace VAT.Core.Combat
{
    public enum TrioKit { Shinkai, Thomas }
    public enum TrioTechnique
    {
        Indra, Raijin, Thunderstep, Absorb, Discharge, ThousandThunders,
        SickKick, SickStep, Unconsciousness, Suplex, Shukoudan, SickPunch
    }

    public static class TrioTechniques
    {
        private static readonly TrioTechnique[] Shinkai =
            { TrioTechnique.Indra, TrioTechnique.Raijin, TrioTechnique.Thunderstep, TrioTechnique.Absorb };
        private static readonly TrioTechnique[] Thomas =
            { TrioTechnique.SickKick, TrioTechnique.SickStep, TrioTechnique.Unconsciousness, TrioTechnique.Suplex, TrioTechnique.Shukoudan };

        public static int Count(TrioKit kit) => Slots(kit).Length;
        private static TrioTechnique[] Slots(TrioKit kit) => kit == TrioKit.Shinkai ? Shinkai : Thomas;

        public static bool TryPick(TrioKit kit, int slot, int charges, out TrioTechnique action)
        {
            var slots = Slots(kit);
            if ((uint)slot >= slots.Length)
            {
                action = default;
                return false;
            }
            action = slots[slot];
            if (action == TrioTechnique.Absorb && charges >= 3) action = TrioTechnique.Discharge;
            return true;
        }

        public static TrioTechnique Ultimate(TrioKit kit) =>
            kit == TrioKit.Shinkai ? TrioTechnique.ThousandThunders : TrioTechnique.SickPunch;

        public static (float Hold, float Roll) ImpactFraming(TrioTechnique action, bool contact) => action switch
        {
            TrioTechnique.ThousandThunders when contact => (.065f, -8),
            TrioTechnique.SickPunch when contact => (.085f, 9),
            TrioTechnique.Suplex when contact => (.055f, 5),
            _ => (0, 0)
        };

        public static (float Cost, float Cooldown, float Duration, float Impact) Timing(TrioTechnique action) => action switch
        {
            TrioTechnique.Indra => (40, 3, .57f, .34f),
            TrioTechnique.Raijin => (35, 5, .82f, .28f),
            TrioTechnique.Thunderstep => (18, 2, .42f, .12f),
            TrioTechnique.Absorb => (0, 3, .42f, .08f),
            TrioTechnique.Discharge => (0, 3, .65f, .30f),
            TrioTechnique.ThousandThunders => (0, 0, 1.38f, 1.03f),
            TrioTechnique.SickKick => (32, 3, .66f, .33f),
            TrioTechnique.SickStep => (12, 2, .44f, .12f),
            TrioTechnique.Unconsciousness => (45, 5, .70f, .48f),
            TrioTechnique.Suplex => (28, 4, .94f, .66f),
            TrioTechnique.Shukoudan => (40, 5, .74f, .49f),
            TrioTechnique.SickPunch => (0, 0, 1.10f, .56f),
            _ => throw new ArgumentOutOfRangeException(nameof(action))
        };
    }
}
