using System;

namespace VAT.Core.Combat
{
    public enum GrabOutcome { None, Active, Escaped, Thrown }
    public enum ClashOutcome { None, Active, PlayerWin, EnemyWin, Draw }

    public sealed class GrabStruggle
    {
        private float resistance;
        public GrabOutcome Outcome { get; private set; }
        public float Progress { get; private set; }
        public float SecondsRemaining { get; private set; }
        public float ThrowDamage => Outcome == GrabOutcome.Thrown ? 18 : 0;
        public float Knockback => Outcome == GrabOutcome.Thrown ? 7 : 0;

        public void Reset()
        {
            Outcome = GrabOutcome.None;
            Progress = SecondsRemaining = 0;
        }

        public bool TryStart(float enemyStrength, float timeoutSeconds = 3)
        {
            DifficultyTuning.CheckAmount(enemyStrength, nameof(enemyStrength), true);
            DifficultyTuning.CheckAmount(timeoutSeconds, nameof(timeoutSeconds), true);
            if (Outcome == GrabOutcome.Active) return false;
            resistance = enemyStrength;
            Progress = 0;
            SecondsRemaining = timeoutSeconds;
            Outcome = GrabOutcome.Active;
            return true;
        }

        public void PushPlayer(float impulse = 0.22f)
        {
            DifficultyTuning.CheckAmount(impulse, nameof(impulse));
            if (Outcome != GrabOutcome.Active) return;
            Progress = Math.Min(1, Progress + impulse / resistance);
            if (Progress >= 1) Outcome = GrabOutcome.Escaped;
        }

        public void Tick(float seconds)
        {
            DifficultyTuning.CheckAmount(seconds, nameof(seconds));
            if (Outcome != GrabOutcome.Active) return;
            Progress = Math.Max(0, Progress - Math.Min(seconds, SecondsRemaining) * 0.2f * resistance);
            SecondsRemaining = Math.Max(0, SecondsRemaining - seconds);
            if (SecondsRemaining == 0) Outcome = GrabOutcome.Thrown;
        }
    }

    public sealed class PowerClash
    {
        private float enemyPressure;
        public ClashOutcome Outcome { get; private set; }
        public float Balance { get; private set; }
        public float SecondsRemaining { get; private set; }
        public float ExplosionDamage => Outcome == ClashOutcome.PlayerWin || Outcome == ClashOutcome.EnemyWin ? 32 : 0;

        public void Reset()
        {
            Outcome = ClashOutcome.None;
            Balance = SecondsRemaining = 0;
        }

        public bool TryStart(float enemyStrength, float timeoutSeconds = 3)
        {
            DifficultyTuning.CheckAmount(enemyStrength, nameof(enemyStrength), true);
            DifficultyTuning.CheckAmount(timeoutSeconds, nameof(timeoutSeconds), true);
            if (Outcome == ClashOutcome.Active) return false;
            enemyPressure = 0.26f * enemyStrength;
            Balance = 0;
            SecondsRemaining = timeoutSeconds;
            Outcome = ClashOutcome.Active;
            return true;
        }

        public void PushPlayer(float impulse = 0.22f)
        {
            DifficultyTuning.CheckAmount(impulse, nameof(impulse));
            if (Outcome != ClashOutcome.Active) return;
            Balance = Math.Min(1, Balance + impulse);
            if (Balance >= 1) Outcome = ClashOutcome.PlayerWin;
        }

        public void Tick(float seconds)
        {
            DifficultyTuning.CheckAmount(seconds, nameof(seconds));
            if (Outcome != ClashOutcome.Active) return;
            Balance = Math.Max(-1, Balance - Math.Min(seconds, SecondsRemaining) * enemyPressure);
            SecondsRemaining = Math.Max(0, SecondsRemaining - seconds);
            if (Balance <= -1) Outcome = ClashOutcome.EnemyWin;
            else if (SecondsRemaining == 0)
                Outcome = Math.Abs(Balance) <= 0.15f ? ClashOutcome.Draw :
                    Balance > 0 ? ClashOutcome.PlayerWin : ClashOutcome.EnemyWin;
        }
    }
}
