using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.Combat
{
    public enum BossActionType { Idle, Approach, ComboAttack, Feint, PhaseSkill, Burst, SwitchTarget, PunishFlask }

    public sealed class BossPhaseDefinition
    {
        public BossPhaseDefinition(float healthThreshold, float damageMultiplier, float speedMultiplier,
            params string[] unlockedSkills)
        {
            DifficultyTuning.CheckAmount(healthThreshold, nameof(healthThreshold));
            DifficultyTuning.CheckAmount(damageMultiplier, nameof(damageMultiplier), true);
            DifficultyTuning.CheckAmount(speedMultiplier, nameof(speedMultiplier), true);
            if (healthThreshold > 1) throw new ArgumentOutOfRangeException(nameof(healthThreshold));
            if (unlockedSkills == null || unlockedSkills.Any(string.IsNullOrWhiteSpace))
                throw new ArgumentException("Skill IDs must be nonempty.", nameof(unlockedSkills));
            HealthThreshold = healthThreshold;
            DamageMultiplier = damageMultiplier;
            SpeedMultiplier = speedMultiplier;
            UnlockedSkills = Array.AsReadOnly((string[])unlockedSkills.Clone());
        }

        public float HealthThreshold { get; }
        public float DamageMultiplier { get; }
        public float SpeedMultiplier { get; }
        public IReadOnlyList<string> UnlockedSkills { get; }
    }

    public readonly struct BossTargetSnapshot
    {
        public BossTargetSnapshot(string id, float healthFraction, bool isDrinkingFlask, bool isStanding,
            float distance, bool isGuarding = false, bool isAttemptingParry = false, float guardAgeSeconds = 0)
        {
            Id = id;
            HealthFraction = healthFraction;
            IsDrinkingFlask = isDrinkingFlask;
            IsStanding = isStanding;
            Distance = distance;
            IsGuarding = isGuarding;
            IsAttemptingParry = isAttemptingParry;
            GuardAgeSeconds = guardAgeSeconds;
        }

        public string Id { get; }
        public float HealthFraction { get; }
        public bool IsDrinkingFlask { get; }
        public bool IsStanding { get; }
        public float Distance { get; }
        public bool IsGuarding { get; }
        public bool IsAttemptingParry { get; }
        public float GuardAgeSeconds { get; }
    }

    public readonly struct BossDecision
    {
        internal BossDecision(BossActionType action, string targetId, float attackDuration, float pause,
            float damageMultiplier, string skillId, bool canFeintOpening)
        {
            Action = action;
            TargetId = targetId;
            AttackDurationSeconds = attackDuration;
            PauseSeconds = pause;
            DamageMultiplier = damageMultiplier;
            SkillId = skillId;
            CanFeintOpening = canFeintOpening;
        }

        public BossActionType Action { get; }
        public string TargetId { get; }
        public float AttackDurationSeconds { get; }
        public float PauseSeconds { get; }
        public float DamageMultiplier { get; }
        public string SkillId { get; }
        public bool CanFeintOpening { get; }
        public bool ShowsAttackTell => DifficultyTuning.ShowAttackTells;
    }

    public sealed class BossAiController
    {
        private readonly BossPhaseDefinition[] phases;
        private int hitsTaken;
        private int attacks;
        private bool lastFeint;
        private bool switchedInCombo;

        public BossAiController(IEnumerable<BossPhaseDefinition> phases = null)
        {
            this.phases = (phases ?? ForPhaseCount(3)).ToArray();
            if (this.phases.Length == 0 || this.phases[0]?.HealthThreshold != 1)
                throw new ArgumentException("The opening phase must include full health.", nameof(phases));
            for (int i = 1; i < this.phases.Length; i++)
                if (this.phases[i] == null || this.phases[i].HealthThreshold >= this.phases[i - 1].HealthThreshold)
                    throw new ArgumentException("Phase thresholds must descend strictly.", nameof(phases));
        }

        public static IReadOnlyList<BossPhaseDefinition> ForPhaseCount(int count)
        {
            if (count < 1) throw new ArgumentOutOfRangeException(nameof(count));
            var phases = new BossPhaseDefinition[count];
            phases[0] = new BossPhaseDefinition(1, 1, 1);
            for (int i = 1; i < count; i++)
                phases[i] = new BossPhaseDefinition(1 - .7f * i / (count - 1), 1 + .15f * i, 1 + .07f * i,
                    i % 2 == 1 ? new[] { "phase-lunge" } : new[] { "phase-smash", "phase-grab" });
            return Array.AsReadOnly(phases);
        }

        public int PhaseIndex { get; private set; }
        public BossPhaseDefinition CurrentPhase => phases[PhaseIndex];
        public string CurrentTargetId { get; private set; }
        public bool BurstReady => hitsTaken >= DifficultyTuning.BossBurstAfterHits;
        public event Action<int> PhaseChanged;

        public void UpdateHealth(float healthFraction)
        {
            DifficultyTuning.CheckAmount(healthFraction, nameof(healthFraction));
            int previous = PhaseIndex;
            while (PhaseIndex + 1 < phases.Length && healthFraction <= phases[PhaseIndex + 1].HealthThreshold)
                PhaseIndex++;
            if (previous != PhaseIndex) PhaseChanged?.Invoke(PhaseIndex);
        }

        public void RecordHitTaken()
        {
            if (!BurstReady) hitsTaken++;
        }

        public void RecordHitLanded()
        {
            if (!BurstReady) hitsTaken = 0;
        }

        public bool TryFeintOpening(BossTargetSnapshot target)
        {
            if (lastFeint || !target.IsStanding ||
                !(target.IsAttemptingParry || target.IsGuarding && target.GuardAgeSeconds >= .3f)) return false;
            lastFeint = true;
            return true;
        }

        public BossDecision Decide(float healthFraction, IEnumerable<BossTargetSnapshot> targets, bool comboInProgress = false,
            float baseAttackDuration = .55f, float basePause = 1f)
        {
            if (targets == null) throw new ArgumentNullException(nameof(targets));
            DifficultyTuning.CheckAmount(baseAttackDuration, nameof(baseAttackDuration), true);
            DifficultyTuning.CheckAmount(basePause, nameof(basePause));
            UpdateHealth(healthFraction);
            var standing = targets.Where(target => target.IsStanding && !string.IsNullOrEmpty(target.Id))
                .OrderByDescending(target => target.IsDrinkingFlask).ThenBy(target => target.HealthFraction)
                .ThenBy(target => target.Distance).ToArray();

            BossDecision Make(BossActionType action, string id, string skill = null, float rate = 1,
                bool canFeint = false) =>
                new BossDecision(action, id, baseAttackDuration * rate /
                    (DifficultyTuning.BossAttackSpeedMultiplier * CurrentPhase.SpeedMultiplier),
                    basePause * DifficultyTuning.BossPauseMultiplier, CurrentPhase.DamageMultiplier, skill, canFeint);

            if (standing.Length == 0)
            {
                CurrentTargetId = null;
                return Make(BossActionType.Idle, null);
            }

            if (!comboInProgress) switchedInCombo = false;
            var target = standing[0];
            var previous = standing.FirstOrDefault(item => item.Id == CurrentTargetId);
            if (BurstReady)
            {
                var inRange = standing.FirstOrDefault(item => item.Distance <= DifficultyTuning.BossBurstRadius);
                if (inRange.Id == null)
                {
                    CurrentTargetId = standing.OrderBy(item => item.Distance).First().Id;
                    return Make(BossActionType.Approach, CurrentTargetId);
                }
                hitsTaken = 0;
                CurrentTargetId = inRange.Id;
                return Make(BossActionType.Burst, inRange.Id);
            }
            if (target.IsDrinkingFlask)
            {
                CurrentTargetId = target.Id;
                return Make(BossActionType.PunishFlask, target.Id, rate: .65f);
            }
            if (comboInProgress && !switchedInCombo && previous.Id != null)
            {
                var next = standing.FirstOrDefault(item => item.Id != previous.Id && item.Distance <= 4);
                if (next.Id != null)
                {
                    switchedInCombo = true;
                    CurrentTargetId = next.Id;
                    return Make(BossActionType.SwitchTarget, next.Id);
                }
            }

            if (comboInProgress && previous.Id != null) target = previous;
            CurrentTargetId = target.Id;
            if (target.Distance > 2.4f) return Make(BossActionType.Approach, target.Id);
            if (TryFeintOpening(target))
                return Make(BossActionType.Feint, target.Id);

            bool canFeintOpening = !lastFeint;
            lastFeint = false;
            var skills = CurrentPhase.UnlockedSkills;
            if (!comboInProgress && ++attacks % 3 == 0 && skills.Count > 0)
                return Make(BossActionType.PhaseSkill, target.Id, skills[(attacks / 3 - 1) % skills.Count]);
            return Make(BossActionType.ComboAttack, target.Id, canFeint: canFeintOpening);
        }
    }
}
