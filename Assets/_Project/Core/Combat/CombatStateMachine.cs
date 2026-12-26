using System;

namespace VAT.Core.Combat
{
    public enum CombatState
    {
        Idle, Move, Dash, GroundCombo, AirCombo, Guard, PerfectParry, Dodge,
        Skill, Ultimate, Hitstun, Knockdown, RiseOnce, Dead
    }

    public enum HitResult { Ignored, PerfectParry, Blocked, Hit, Knockdown }

    public sealed class CombatStateMachine
    {
        private float guardAge;
        private float drinkRemaining;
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
        public int MaxFlaskCharges { get; }
        public float Health { get; private set; }
        public float Guard { get; private set; }
        public int FlaskCharges { get; private set; }
        public bool HasRisen { get; private set; }
        public bool IsDrinking => drinkRemaining > 0;
        public CombatState State { get; private set; }
        public bool IsStanding => Health > 0 && State != CombatState.RiseOnce;
        public bool IsFree => !IsDrinking && (State == CombatState.Idle || State == CombatState.Move);

        public void StartFight()
        {
            moving = false;
            guardAge = drinkRemaining = 0;
            Health = MaxHealth;
            Guard = MaxGuard;
            FlaskCharges = MaxFlaskCharges;
            HasRisen = false;
            State = CombatState.Idle;
        }

        public void Tick(float seconds)
        {
            DifficultyTuning.CheckAmount(seconds, nameof(seconds));
            if (State == CombatState.Guard) guardAge += seconds;
            if (!IsDrinking) return;

            drinkRemaining = Math.Max(0, drinkRemaining - seconds);
            if (!IsDrinking)
                Health = Math.Min(MaxHealth, Health + MaxHealth * DifficultyTuning.FlaskHealFraction);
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
            return true;
        }

        public void FinishAction()
        {
            switch (State)
            {
                case CombatState.Dash:
                case CombatState.Dodge:
                case CombatState.PerfectParry:
                case CombatState.GroundCombo:
                case CombatState.AirCombo:
                case CombatState.Skill:
                case CombatState.Ultimate:
                case CombatState.Hitstun:
                case CombatState.RiseOnce:
                    ReturnToMovement();
                    break;
            }
        }

        public HitResult ReceiveHit(float damage, float guardDamage, bool parryable = true, bool interrupt = true)
        {
            DifficultyTuning.CheckAmount(damage, nameof(damage));
            DifficultyTuning.CheckAmount(guardDamage, nameof(guardDamage));
            if (!IsStanding || (damage == 0 && guardDamage == 0)) return HitResult.Ignored;

            if (State == CombatState.Guard && parryable)
            {
                if (guardAge <= DifficultyTuning.PerfectParryWindowSeconds)
                {
                    State = CombatState.PerfectParry;
                    return HitResult.PerfectParry;
                }

                Guard = Math.Max(0, Guard - guardDamage);
                if (Guard > 0) return HitResult.Blocked;
            }

            drinkRemaining = 0;
            Health = Math.Max(0, Health - damage);
            if (Health > 0)
            {
                if (interrupt) State = CombatState.Hitstun;
                return HitResult.Hit;
            }

            State = HasRisen ? CombatState.Dead : CombatState.Knockdown;
            return HitResult.Knockdown;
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
