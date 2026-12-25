using System;

namespace VAT.Core.Combat
{
    public enum CombatState
    {
        Idle, Move, Dash, GroundCombo, AirCombo, Guard, PerfectParry, Dodge,
        Skill, Ultimate, Hitstun, Knockdown, RiseOnce, Dead,
        GuardBroken, Grab, PowerClash, Transforming
    }

    public enum HitResult { Ignored, PerfectParry, Blocked, Hit, Knockdown }

    public sealed class CombatStateMachine
    {
        private float guardAge;
        private float drinkRemaining;
        private float dodgeRemaining;
        private float guardBreakRemaining;
        private bool startingGuardBreak;
        private bool moving;

        public CombatStateMachine(float maxHealth, float maxGuard, int extraFlaskCharges = 0)
        {
            DifficultyTuning.CheckAmount(maxHealth, nameof(maxHealth), true);
            DifficultyTuning.CheckAmount(maxGuard, nameof(maxGuard));
            if (extraFlaskCharges < 0) throw new ArgumentOutOfRangeException(nameof(extraFlaskCharges));
            MaxHealth = maxHealth;
            MaxGuard = maxGuard;
            MaxFlaskCharges = checked(DifficultyTuning.BaseFlaskCharges + extraFlaskCharges);
            StartFight();
        }

        public float MaxHealth { get; }
        public float MaxGuard { get; }
        public float GuardLimit { get; private set; }
        public int MaxFlaskCharges { get; }
        public float Health { get; private set; }
        public float Guard { get; private set; }
        public int FlaskCharges { get; private set; }
        public bool HasRisen { get; private set; }
        public bool IsDrinking => drinkRemaining > 0;
        public bool IsInvulnerable => State == CombatState.Dodge && dodgeRemaining > 0;
        public bool IsGuardBroken => guardBreakRemaining > 0 && IsStanding;
        public float GuardAgeSeconds => State == CombatState.Guard ? guardAge : 0;
        public CombatState State { get; private set; }
        public bool IsStanding => Health > 0 && State != CombatState.RiseOnce;
        public bool IsFree => !IsDrinking && (State == CombatState.Idle || State == CombatState.Move);

        public void StartFight()
        {
            moving = startingGuardBreak = false;
            guardAge = drinkRemaining = dodgeRemaining = guardBreakRemaining = 0;
            Health = MaxHealth;
            GuardLimit = MaxGuard;
            Guard = MaxGuard;
            FlaskCharges = MaxFlaskCharges;
            HasRisen = false;
            State = CombatState.Idle;
        }

        public void Tick(float seconds) => Tick(seconds, true);

        internal void Tick(float seconds, bool regenerateGuard)
        {
            DifficultyTuning.CheckAmount(seconds, nameof(seconds));
            dodgeRemaining = Math.Max(0, dodgeRemaining - seconds);
            float regenSeconds = seconds;
            if (IsGuardBroken)
            {
                if (startingGuardBreak)
                {
                    startingGuardBreak = false;
                    State = CombatState.GuardBroken;
                }
                regenSeconds = Math.Max(0, seconds - guardBreakRemaining);
                guardBreakRemaining = Math.Max(0, guardBreakRemaining - seconds);
                if (guardBreakRemaining == 0 && State == CombatState.GuardBroken) ReturnToMovement();
            }
            if (State == CombatState.Guard) guardAge += seconds;
            else if (regenerateGuard && IsStanding && State != CombatState.Hitstun && State != CombatState.GuardBroken)
                Guard = Math.Min(GuardLimit, Guard + regenSeconds * DifficultyTuning.GuardRegenPerSecond);
            if (!IsDrinking) return;

            drinkRemaining = Math.Max(0, drinkRemaining - seconds);
            if (!IsDrinking)
                Health = Math.Min(MaxHealth, Health + MaxHealth * DifficultyTuning.FlaskHealFraction);
        }

        public void SetAllyGuard(bool ally)
        {
            GuardLimit = MaxGuard * (ally ? DifficultyTuning.AllyGuardFraction : 1);
            Guard = Math.Min(Guard, GuardLimit);
        }

        public void SetMoving(bool value)
        {
            moving = value;
            if (State == CombatState.Idle || State == CombatState.Move) ReturnToMovement();
        }

        public bool TryStartGuard()
        {
            if (!IsFree || Guard <= 0) return false;
            guardAge = 0;
            State = CombatState.Guard;
            return true;
        }

        public void ReleaseGuard()
        {
            if (State == CombatState.Guard) ReturnToMovement();
        }

        public bool CanStartAction(CombatState action)
        {
            switch (action)
            {
                case CombatState.Dash:
                case CombatState.Dodge:
                case CombatState.Skill:
                case CombatState.Ultimate:
                case CombatState.Grab:
                case CombatState.PowerClash:
                case CombatState.Transforming:
                case CombatState.GroundCombo:
                case CombatState.AirCombo:
                    return IsFree || State == CombatState.GroundCombo || State == CombatState.AirCombo;
                default:
                    return false;
            }
        }

        public bool TryStartAction(CombatState action)
        {
            if (!CanStartAction(action)) return false;
            State = action;
            dodgeRemaining = action == CombatState.Dodge ? DifficultyTuning.DodgeInvulnerabilitySeconds : 0;
            return true;
        }

        public bool CanEnterContest => IsStanding && !IsInvulnerable && !IsGuardBroken &&
            State != CombatState.Hitstun && State != CombatState.Grab && State != CombatState.PowerClash &&
            State != CombatState.Ultimate;

        public bool TryEnterContest(CombatState action)
        {
            if (action != CombatState.Grab && action != CombatState.PowerClash || !CanEnterContest) return false;
            drinkRemaining = 0;
            State = action;
            return true;
        }

        public void FinishAction()
        {
            switch (State)
            {
                case CombatState.Hitstun when IsGuardBroken:
                    startingGuardBreak = false;
                    State = CombatState.GuardBroken;
                    break;
                case CombatState.Dash:
                case CombatState.Dodge:
                case CombatState.PerfectParry:
                case CombatState.GroundCombo:
                case CombatState.AirCombo:
                case CombatState.Skill:
                case CombatState.Ultimate:
                case CombatState.Hitstun:
                case CombatState.RiseOnce:
                case CombatState.Grab:
                case CombatState.PowerClash:
                case CombatState.Transforming:
                    ReturnToMovement();
                    break;
            }
        }

        public HitResult ReceiveHit(float damage, float guardDamage, bool parryable = true)
            => ReceiveHit(damage, guardDamage, parryable, false);

        public HitResult ReceiveHit(float damage, float guardDamage, bool parryable, bool forceGuardBreak)
        {
            DifficultyTuning.CheckAmount(damage, nameof(damage));
            DifficultyTuning.CheckAmount(guardDamage, nameof(guardDamage));
            if (!IsStanding || IsInvulnerable || (damage == 0 && guardDamage == 0 && !forceGuardBreak))
                return HitResult.Ignored;

            startingGuardBreak = false;
            if (State == CombatState.Guard && parryable)
            {
                if (guardAge <= DifficultyTuning.PerfectParryWindowSeconds)
                {
                    State = CombatState.PerfectParry;
                    return HitResult.PerfectParry;
                }

                Guard = forceGuardBreak ? 0 : Math.Max(0, Guard - guardDamage);
                if (Guard > 0) return HitResult.Blocked;
                guardBreakRemaining = DifficultyTuning.GuardBreakStunSeconds;
                startingGuardBreak = true;
            }

            drinkRemaining = 0;
            Health = Math.Max(0, Health - damage);
            if (Health > 0)
            {
                State = CombatState.Hitstun;
                return HitResult.Hit;
            }

            guardBreakRemaining = 0;
            startingGuardBreak = false;
            State = HasRisen ? CombatState.Dead : CombatState.Knockdown;
            return HitResult.Knockdown;
        }

        public bool ReviveBetweenFights()
        {
            bool fallen = State == CombatState.Knockdown || State == CombatState.Dead;
            moving = startingGuardBreak = false;
            guardAge = drinkRemaining = dodgeRemaining = guardBreakRemaining = 0;
            HasRisen = false;
            State = CombatState.Idle;
            if (fallen) Health = MaxHealth * DifficultyTuning.BetweenFightsReviveHealthFraction;
            return fallen;
        }

        public bool TryRise()
        {
            if (State != CombatState.Knockdown || HasRisen) return false;
            HasRisen = true;
            Health = MaxHealth * DifficultyTuning.RiseHealthFraction;
            State = CombatState.RiseOnce;
            return true;
        }

        public void GiveUp()
        {
            if (State == CombatState.Knockdown) State = CombatState.Dead;
        }

        public bool TryDrinkFlask()
        {
            if (!IsFree || FlaskCharges == 0 || Health >= MaxHealth) return false;
            FlaskCharges--;
            drinkRemaining = DifficultyTuning.FlaskDrinkSeconds;
            return true;
        }

        private void ReturnToMovement() => State = moving ? CombatState.Move : CombatState.Idle;
    }
}
