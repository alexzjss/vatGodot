namespace VAT.Core.Combat
{
    public static class DifficultyTuning
    {
        public const float PerfectParryWindowSeconds = 0.11f;
        public const int BaseFlaskCharges = 1;
        public const float FlaskHealFraction = 0.35f;
        public const float FlaskDrinkSeconds = 1.4f;
        public const float AllyDamageMultiplier = 0.20f;
        public const float BossHpMultiplierVsTrio = 1.60f;
        public const bool ShowAttackTells = false;
        public const float RiseHealthFraction = 0.30f;
        public const float HeroSwapCooldownSeconds = 6f;
        public const float UltimateCutsceneSeconds = 1.2f;
        public const int BossBurstAfterHits = 4;
        public const float BossBurstRadius = 4.6f;
        public const float BossPauseMultiplier = 0.65f;
        public const float BossAttackSpeedMultiplier = 1.10f;
        public const float DodgeInvulnerabilitySeconds = 0.22f;
        public const float GuardRegenPerSecond = 6f;
        public const float GuardBreakStunSeconds = 1.25f;
        public const float AllyGuardFraction = 0.25f;
        public const float BetweenFightsReviveHealthFraction = 0.30f;

        internal static void CheckAmount(float amount, string name, bool positive = false)
        {
            if (float.IsNaN(amount) || float.IsInfinity(amount) || (positive ? amount <= 0 : amount < 0))
                throw new System.ArgumentOutOfRangeException(name);
        }

        internal static float BossHp(float baseHealth, int heroCount) =>
            baseHealth * (heroCount == 3 ? BossHpMultiplierVsTrio : 1f);
    }
}
