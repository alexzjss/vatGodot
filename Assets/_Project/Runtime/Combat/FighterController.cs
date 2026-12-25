using System;
using System.Linq;
using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.Combat;
using VAT.Runtime.Data;

namespace VAT.Runtime.Combat
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(CharacterController))]
    public sealed class FighterController : MonoBehaviour
    {
        [SerializeField] private FighterDataSO data;
        [SerializeField] private Animator animator;
        [SerializeField] private bool readPlayerInput;
        [SerializeField] private FighterController opponent;
        [SerializeField] private Transform cameraReference;
        [SerializeField, Min(0)] private float moveSpeed = 5;
        [SerializeField, Min(0)] private float dashSpeed = 11;
        [SerializeField, Min(0)] private float strikeRange = 3;
        [SerializeField, Min(0)] private float lightDamage = 10;
        [SerializeField, Min(0)] private float heavyDamage = 18;
        [SerializeField, Min(0)] private float chargePerHit = 20;
        [SerializeField, Min(0.01f)] private float recoverySeconds = 0.4f;

        private static readonly SkillCatalog Catalog = SkillCatalog.CreateDefault();
        private static readonly int StateParameter = Animator.StringToHash("CombatState");
        private static readonly int GroundedParameter = Animator.StringToHash("Grounded");
        private static readonly int StrikeParameter = Animator.StringToHash("Strike");
        private static readonly int ActionParameter = Animator.StringToHash("Action");
        private CharacterController body;
        private Vector3 moveDirection, dashDirection, lungeDirection, knockback;
        private float verticalSpeed, recovery, impactDelay, mobility, chainWindow, hitstop, mark, disarm;
        private Action pendingImpact;
        private ComboInput? bufferedAttack;
        private bool tickCombat = true;
        private bool offensiveGrab;
        private FighterController contestPartner;
        private readonly GrabStruggle grab = new GrabStruggle();
        private readonly PowerClash clash = new PowerClash();
        private ElementalReactions aura = new ElementalReactions();

        public CombatStateMachine Combat { get; private set; }
        public ComboSystem Combo { get; private set; }
        public SkillLoadoutRuntime Loadout { get; private set; }
        public FighterController Opponent => opponent;
        public bool IsInUltimate => Combat?.State == CombatState.Ultimate && Loadout?.ActiveUltimate != null;
        public bool IsInContest => Combat?.State == CombatState.Grab || Combat?.State == CombatState.PowerClash;
        public float ContestProgress => grab.Outcome == GrabOutcome.Active ? grab.Progress : (clash.Balance + 1) * .5f;
        public ElementType LastElement => aura.LastElement;
        public bool CanUseWeapon => disarm <= 0;
        public bool HasPendingAttack => pendingImpact != null && Combat.State == CombatState.Skill;
        internal bool CanCancelOpening => HasPendingAttack && impactDelay > DifficultyTuning.PerfectParryWindowSeconds;
        public event Action<FighterController, CombatFeedbackEvent> Impact;
        public event Action ActualHitTaken;
        public event Action ActualHitLanded;

        private bool HasAnimator => animator != null && animator.runtimeAnimatorController != null;
        private float Speed => Loadout?.SpeedMultiplier ?? 1;
        private float Power => Loadout?.DamageMultiplier ?? 1;

        private void Awake()
        {
            body = GetComponent<CharacterController>();
            if (animator == null) animator = GetComponent<Animator>();
            Combat ??= new CombatStateMachine(data == null ? 100 : data.MaxHealth,
                data == null ? 30 : data.MaxGuard, data == null ? 0 : data.ExtraFlaskCharges);
            Combo ??= new ComboSystem();
            if (Loadout == null && Catalog.FindKit(data?.FighterId) is CharacterKit kit)
                Loadout = new SkillLoadoutRuntime(kit, Combo);
        }

        public void Configure(FighterController target, Transform view, bool playerControlled)
        {
            opponent = target;
            cameraReference = view;
            readPlayerInput = playerControlled;
        }

        public void BindCombat(CombatStateMachine combat, ComboSystem combo, string characterId = null)
        {
            CancelCombatLinks();
            Combat = combat;
            Combo = combo;
            var kit = Catalog.FindKit(characterId ?? data?.FighterId);
            Loadout = kit == null ? null : new SkillLoadoutRuntime(kit, combo);
            tickCombat = false;
            aura = new ElementalReactions();
            moveDirection = dashDirection = knockback = Vector3.zero;
            verticalSpeed = hitstop = mark = disarm = 0;
        }

        public void PlaceAt(Vector3 position)
        {
            var controller = body == null ? GetComponent<CharacterController>() : body;
            var wasEnabled = controller.enabled;
            controller.enabled = false;
            transform.position = position;
            controller.enabled = wasEnabled;
            verticalSpeed = 0;
        }

        private void Update()
        {
            float delta = Time.deltaTime;
            if (tickCombat) Combat.Tick(delta);
            if (readPlayerInput) PollInput();
            if (hitstop > 0)
            {
                hitstop = Mathf.Max(0, hitstop - delta);
                if (HasAnimator) animator.speed = 0;
                return;
            }
            if (HasAnimator) animator.speed = Speed;
            if (tickCombat) TickLoadout(delta);
            TickContest(delta);
            if (!IsInContest) TickAction(delta);
            MoveBody(delta);
        }

        internal void TickLoadout(float delta)
        {
            aura.Tick(delta);
            mark = Mathf.Max(0, mark - delta);
            disarm = Mathf.Max(0, disarm - delta);
            bool resolving = IsInUltimate;
            Loadout?.Tick(delta);
            if (resolving && !IsInUltimate) ResolveUltimate();
        }

        private void TickAction(float delta)
        {
            if (recovery > 0)
            {
                recovery -= delta;
                impactDelay -= delta;
                if (impactDelay <= 0 && !IsInUltimate) Strike();
                if (recovery <= 0) CompleteAction();
                return;
            }
            if (chainWindow <= 0) return;
            chainWindow -= delta;
            if (chainWindow <= 0) Combo.ResetChain();
        }

        private void MoveBody(float delta)
        {
            var state = Combat.State;
            var direction = Combat.IsFree ? moveDirection * moveSpeed * Speed : Vector3.zero;
            if (Combat.IsDrinking) direction = moveDirection * Mathf.Min(moveSpeed, 2);
            if (state == CombatState.Dash || state == CombatState.Dodge) direction = dashDirection * dashSpeed * Speed;
            if (mobility > 0)
            {
                direction += lungeDirection * dashSpeed * Speed;
                mobility -= delta;
            }
            if (body.isGrounded && verticalSpeed < 0) verticalSpeed = -2;
            verticalSpeed += Physics.gravity.y * delta;
            body.Move((direction + knockback + Vector3.up * verticalSpeed) * delta);
            knockback = Vector3.MoveTowards(knockback, Vector3.zero, delta * 20);

            if (Combat.IsStanding)
            {
                var face = opponent == null ? moveDirection : opponent.transform.position - transform.position;
                face.y = 0;
                if (face.sqrMagnitude > 0.001f) transform.rotation = Quaternion.LookRotation(face);
            }
            if (!HasAnimator) return;
            animator.SetInteger(StateParameter, (int)state);
            animator.SetBool(GroundedParameter, body.isGrounded);
        }

        public void SetMove(Vector2 input)
        {
            var origin = cameraReference == null ? Vector3.forward : cameraReference.forward;
            var forward = Vector3.ProjectOnPlane(origin, Vector3.up).normalized;
            if (forward.sqrMagnitude < 0.001f) forward = Vector3.forward;
            var right = Vector3.Cross(Vector3.up, forward);
            moveDirection = Vector3.ClampMagnitude(right * input.x + forward * input.y, 1);
            Combat.SetMoving(moveDirection.sqrMagnitude > 0.001f);
        }

        public bool TryAttack(ComboInput input)
        {
            if (disarm > 0 || !Combat.CanStartAction(CombatState.GroundCombo)) return false;
            if (recovery > 0)
            {
                bufferedAttack = input;
                return true;
            }

            if (body.isGrounded) Combo.Land();
            bool airborne = Combo.IsAirborne || !body.isGrounded && verticalSpeed > 0;
            var state = airborne ? CombatState.AirCombo : CombatState.GroundCombo;
            var strike = Combo.Attack(input, airborne);
            if (strike == ComboStrike.None) return false;
            Combat.TryStartAction(state);
            float damage = (input == ComboInput.Light ? lightDamage : heavyDamage) * Combo.ComboDamageMultiplier * Power;
            BeginAction(recoverySeconds / Speed, () =>
            {
                if (strike == ComboStrike.AirSlam) verticalSpeed = -8;
                var result = DealHit(opponent, damage, strikeRange, Loadout?.ActiveTransformation?.Element ?? ElementType.None,
                    forceGuardBreak: strike == ComboStrike.GuardBreak);
                if (strike == ComboStrike.Launcher)
                {
                    if (result != HitResult.Hit) Combo.ResetChain();
                    else
                    {
                        verticalSpeed = 6.2f;
                        opponent.verticalSpeed = 6.8f;
                    }
                }
                if (result != HitResult.Hit || opponent == null) return;
                if (strike == ComboStrike.AirLight && !body.isGrounded)
                {
                    verticalSpeed = Mathf.Max(verticalSpeed, 2.35f);
                    if (!opponent.body.isGrounded) opponent.verticalSpeed = Mathf.Max(opponent.verticalSpeed, 2.35f);
                }
                if (strike == ComboStrike.AirSlam) opponent.verticalSpeed = -9;
                if (strike == ComboStrike.Knockback) opponent.PushAwayFrom(this, 6);
            }, strike);
            return true;
        }

        public bool TryDash(bool dodge = false)
        {
            if (!dodge && Combo.IsLaunchPending && pendingImpact != null) return false;
            if (!Combat.TryStartAction(dodge ? CombatState.Dodge : CombatState.Dash)) return false;
            bool chase = !dodge && Combo.IsAirborne && Combo.TryAirChase();
            if (!chase) Combo.ResetChain();
            dashDirection = chase && opponent != null ? DirectionTo(opponent) :
                moveDirection.sqrMagnitude > 0.001f ? moveDirection.normalized : transform.forward;
            if (chase) verticalSpeed = Mathf.Max(verticalSpeed, 3);
            bufferedAttack = null;
            BeginAction(dodge ? DifficultyTuning.DodgeInvulnerabilitySeconds : .16f, null,
                chase ? ComboStrike.AirChase : ComboStrike.None);
            return true;
        }

        public bool TrySkillAt(int slot) => Loadout != null && slot >= 0 && slot < Loadout.Kit.Skills.Count &&
            TrySkill(Loadout.Kit.Skills[slot].Id);

        public bool TrySkill(string id)
        {
            if (disarm > 0 || !Combat.CanStartAction(CombatState.Skill) || Loadout == null ||
                !Loadout.TryUseSkill(id, out var skill)) return false;
            Combat.TryStartAction(CombatState.Skill);
            ExecuteSkill(skill);
            return true;
        }

        public bool TrySkill(SkillDataSO skill)
        {
            if (skill == null || disarm > 0 || !Combat.CanStartAction(CombatState.Skill) ||
                !Combo.TrySpendEnergy(skill.EnergyCost)) return false;
            Combat.TryStartAction(CombatState.Skill);
            BeginAction(skill.RecoverySeconds / Speed, () => DealHit(opponent, skill.Damage * Power, strikeRange));
            return true;
        }

        internal void ExecuteSkill(SkillDefinition skill)
        {
            var target = opponent;
            float duration = skill.RecoverySeconds / Speed;
            BeginAction(duration, () =>
            {
                if (skill.Effect == SkillEffect.Mobility) return;
                if (skill.Effect == SkillEffect.Projectile)
                {
                    if (!InRange(target, skill.Range)) return;
                    var sourceState = Combat;
                    var targetState = target.Combat;
                    float damage = skill.Damage * Power;
                    CombatProjectile.Launch(this, target, skill.Element, skill.Range, skill.Id == "eakatta", () =>
                    {
                        if (isActiveAndEnabled && Combat == sourceState && target.Combat == targetState)
                            ApplyHit(target, damage, skill.Element);
                    });
                    return;
                }
                var result = DealHit(target, skill.Damage * Power, skill.Range, skill.Element,
                    forceGuardBreak: skill.Effect == SkillEffect.BreakGuard);
                if (result != HitResult.Hit) return;
                switch (skill.Effect)
                {
                    case SkillEffect.Launch: target.verticalSpeed = 6.6f; break;
                    case SkillEffect.Mark: target.mark = 4; break;
                    case SkillEffect.Disarm: target.disarm = 1.3f; break;
                    case SkillEffect.Burst: target.PushAwayFrom(this, 5); break;
                }
            }, impactFraction: skill.Effect == SkillEffect.Projectile ? .72f : .45f);
            if (skill.Effect == SkillEffect.Mobility)
            {
                verticalSpeed = 6;
                lungeDirection = moveDirection.sqrMagnitude > .01f ? moveDirection.normalized : transform.forward;
                mobility = duration;
            }
            else if (skill.Effect == SkillEffect.Lunge && InRange(target, skill.Range))
            {
                lungeDirection = DirectionTo(target);
                mobility = Mathf.Min(duration * .4f, (Vector3.Distance(transform.position, target.transform.position) - 1) /
                    Mathf.Max(1, dashSpeed * Speed));
            }
        }

        public bool TryUltimate()
        {
            var ultimate = Loadout?.Kit.Ultimates.FirstOrDefault(item => !item.IsTeamResonance);
            return ultimate != null && TryUltimate(ultimate.Id);
        }

        public bool TryUltimate(string id)
        {
            if (!Combat.CanStartAction(CombatState.Ultimate) || Loadout == null ||
                !Loadout.TryUseUltimate(id, out var ultimate)) return false;
            Combat.TryStartAction(CombatState.Ultimate);
            ExecuteUltimate(ultimate);
            return true;
        }

        internal void ExecuteUltimate(UltimateDefinition ultimate)
        {
            var target = opponent;
            BeginAction(0, () => DealHit(target, ultimate.Damage * Power, ultimate.Range, ultimate.Element,
                parryable: false));
        }

        public bool SkipUltimateCloseUp()
        {
            if (!IsInUltimate || !Loadout.SkipUltimateCutscene()) return false;
            ResolveUltimate();
            return true;
        }

        private void ResolveUltimate()
        {
            Strike();
            CompleteAction();
        }

        public bool TryTransformAt(int slot)
        {
            if (Loadout == null || slot < 0 || slot >= Loadout.Kit.Transformations.Count ||
                !Combat.CanStartAction(CombatState.Transforming) ||
                !Loadout.TryTransform(Loadout.Kit.Transformations[slot].Id)) return false;
            Combat.TryStartAction(CombatState.Transforming);
            BeginAction(.27f, null);
            return true;
        }

        public bool TryStartContest(FighterController other, bool powerClash, float enemyStrength = 1,
            bool throwing = false)
        {
            var state = powerClash ? CombatState.PowerClash : CombatState.Grab;
            if (other == this || !InRange(other, 3) || !Combat.CanEnterContest || !other.Combat.CanEnterContest ||
                (throwing || powerClash) && !Combat.CanStartAction(state) ||
                contestPartner != null || other.contestPartner != null) return false;
            if (powerClash ? !clash.TryStart(enemyStrength) : !grab.TryStart(enemyStrength)) return false;
            Combat.TryEnterContest(state);
            other.Combat.TryEnterContest(state);
            ClearAction();
            other.ClearAction();
            Combo.ResetChain();
            other.Combo.ResetChain();
            offensiveGrab = throwing && !powerClash;
            contestPartner = other;
            other.contestPartner = this;
            return true;
        }

        public bool PushContest()
        {
            if (!IsInContest) return false;
            if (grab.Outcome == GrabOutcome.Active) grab.PushPlayer();
            if (clash.Outcome == ClashOutcome.Active) clash.PushPlayer();
            return true;
        }

        private void TickContest(float delta)
        {
            if (contestPartner == null) return;
            bool ownsGrab = Combat.State == CombatState.Grab && grab.Outcome != GrabOutcome.None;
            bool ownsClash = Combat.State == CombatState.PowerClash && clash.Outcome != ClashOutcome.None;
            if (!ownsGrab && !ownsClash) return;
            if (ownsGrab) grab.Tick(delta);
            if (ownsClash) clash.Tick(delta);
            if (ownsGrab && grab.Outcome == GrabOutcome.Active || ownsClash && clash.Outcome == ClashOutcome.Active) return;
            var partner = contestPartner;
            CancelContest();
            if (ownsGrab && (offensiveGrab ? grab.Outcome == GrabOutcome.Escaped : grab.Outcome == GrabOutcome.Thrown))
            {
                var thrower = offensiveGrab ? this : partner;
                var victim = offensiveGrab ? partner : this;
                thrower.DealHit(victim, offensiveGrab ? 18 : grab.ThrowDamage, 4, parryable: false, charge: offensiveGrab);
                victim.PushAwayFrom(thrower, offensiveGrab ? 7 : grab.Knockback);
                victim.verticalSpeed = 3;
            }
            else if (ownsClash && clash.ExplosionDamage > 0)
            {
                var winner = clash.Outcome == ClashOutcome.PlayerWin ? this : partner;
                var loser = winner == this ? partner : this;
                winner.DealHit(loser, clash.ExplosionDamage, 4, parryable: false);
                loser.PushAwayFrom(winner, 6);
            }
            grab.Reset();
            clash.Reset();
        }

        private void CancelContest()
        {
            var other = contestPartner;
            contestPartner = null;
            if (IsInContest) Combat.FinishAction();
            if (other == null) return;
            other.contestPartner = null;
            if (other.IsInContest) other.Combat.FinishAction();
        }

        internal void CancelCombatLinks()
        {
            if (contestPartner != null)
            {
                contestPartner.grab.Reset();
                contestPartner.clash.Reset();
                CancelContest();
            }
            grab.Reset();
            clash.Reset();
            if (IsInUltimate)
            {
                Loadout.CancelUltimate();
                Combat.FinishAction();
            }
            ClearAction();
        }

        public HitResult ReceiveHit(float damage, float guardDamage) => ReceiveHit(damage, guardDamage, true, false);

        private HitResult ReceiveHit(float damage, float guardDamage, bool parryable, bool forceGuardBreak)
        {
            var result = Combat.ReceiveHit(damage, guardDamage, parryable, forceGuardBreak);
            if (result != HitResult.Hit && result != HitResult.PerfectParry && result != HitResult.Knockdown) return result;
            CancelCombatLinks();
            Loadout?.CancelUltimate();
            Combo.ResetChain();
            BeginAction(recoverySeconds, null);
            if (result != HitResult.PerfectParry) ActualHitTaken?.Invoke();
            return result;
        }

        internal bool TryBossStrike(float damage, float duration, float range, bool parryable, bool forceGuardBreak,
            FighterController[] burstTargets = null)
        {
            if (!CanUseWeapon || !Combat.TryStartAction(CombatState.Skill)) return false;
            BeginAction(duration, () =>
            {
                if (burstTargets == null)
                    DealHit(opponent, damage, range, parryable: parryable, forceGuardBreak: forceGuardBreak, charge: false);
                else
                    foreach (var target in burstTargets)
                        if (DealHit(target, damage, range, parryable: false, charge: false) == HitResult.Hit)
                            target.PushAwayFrom(this, 6);
            }, damage >= 14 ? ComboStrike.Heavy : ComboStrike.Light, impactFraction: .65f);
            return true;
        }

        internal bool TryFeint(float duration)
        {
            if (!Combat.TryStartAction(CombatState.Skill)) return false;
            BeginAction(duration, null, ComboStrike.Heavy);
            return true;
        }

        internal void InterruptForBurst()
        {
            if (Combat.State != CombatState.Hitstun || Combat.IsGuardBroken) return;
            ClearAction();
            Combat.FinishAction();
        }

        internal void CancelOpening()
        {
            pendingImpact = null;
            recovery = .16f;
        }

        internal void AssistStrike(FighterController target, float damage, ElementType element) =>
            DealHit(target, damage * Power, 4, element);

        private HitResult DealHit(FighterController target, float damage, float range, ElementType element = ElementType.None,
            bool parryable = true, bool forceGuardBreak = false, bool charge = true)
        {
            return InRange(target, range)
                ? ApplyHit(target, damage, element, parryable, forceGuardBreak, charge) : HitResult.Ignored;
        }

        private HitResult ApplyHit(FighterController target, float damage, ElementType element,
            bool parryable = true, bool forceGuardBreak = false, bool charge = true)
        {
            var predicted = target.aura.Preview(element);
            var result = target.ReceiveHit(damage * predicted.DamageMultiplier * (target.mark > 0 ? 1.15f : 1),
                damage, parryable, forceGuardBreak);
            if (result == HitResult.PerfectParry)
            {
                ReceiveHit(12, 0, false, false);
                var parry = new CombatFeedbackEvent(ElementType.None, ElementalReaction.None, 1, .07f, .75f);
                target.hitstop = hitstop = parry.HitstopSeconds;
                target.Impact?.Invoke(target, parry);
                return result;
            }
            if (result == HitResult.Blocked)
            {
                var block = new CombatFeedbackEvent(ElementType.None, ElementalReaction.None, 1, .03f, .32f);
                target.hitstop = hitstop = block.HitstopSeconds;
                target.Impact?.Invoke(target, block);
            }
            if (result != HitResult.Hit && result != HitResult.Knockdown) return result;
            var feedback = target.aura.Apply(element);
            target.hitstop = hitstop = feedback.HitstopSeconds;
            target.Impact?.Invoke(target, feedback);
            ActualHitLanded?.Invoke();
            if (!charge) return result;
            Combo.GainEnergy(chargePerHit);
            if (Combat.State != CombatState.Ultimate) Combo.GainGauge(chargePerHit);
            return result;
        }

        public bool TryRise()
        {
            if (!Combat.TryRise()) return false;
            BeginAction(recoverySeconds, null);
            return true;
        }

        public void Strike()
        {
            if (IsInUltimate) return;
            var impact = pendingImpact;
            pendingImpact = null;
            impact?.Invoke();
        }

        public void EndRecovery()
        {
            if (IsInUltimate || IsInContest) return;
            Strike();
            CompleteAction();
        }

        internal void ExitArenaSlot()
        {
            CancelCombatLinks();
            Combat.ReleaseGuard();
            Combat.FinishAction();
            Combo.ResetChain();
            SetMove(Vector2.zero);
        }

        private void CompleteAction()
        {
            var next = bufferedAttack;
            var state = Combat.State;
            ClearAction();
            Combat.FinishAction();
            if (state == CombatState.GroundCombo || state == CombatState.AirCombo ||
                state == CombatState.Dash && Combo.IsAirborne)
                chainWindow = .38f;
            else Combo.ResetChain();
            if (next.HasValue) TryAttack(next.Value);
        }

        private void BeginAction(float duration, Action impact, ComboStrike strike = ComboStrike.None,
            float impactFraction = .5f)
        {
            ClearAction();
            recovery = duration;
            impactDelay = duration * impactFraction;
            pendingImpact = impact;
            if (!HasAnimator) return;
            animator.SetInteger(StrikeParameter, (int)strike);
            animator.SetTrigger(ActionParameter);
        }

        private void ClearAction()
        {
            pendingImpact = null;
            bufferedAttack = null;
            recovery = chainWindow = impactDelay = mobility = 0;
        }

        private bool InRange(FighterController target, float range) => target != null && target.isActiveAndEnabled &&
            (target.transform.position - transform.position).sqrMagnitude <= range * range;

        private Vector3 DirectionTo(FighterController target) =>
            Vector3.ProjectOnPlane(target.transform.position - transform.position, Vector3.up).normalized;

        private void PushAwayFrom(FighterController source, float speed) => knockback = -DirectionTo(source) * speed;

        private void PollInput()
        {
            var keyboard = Keyboard.current;
            if (keyboard == null) return;
            SetMove(new Vector2(Axis(keyboard.dKey.isPressed, keyboard.aKey.isPressed),
                Axis(keyboard.wKey.isPressed, keyboard.sKey.isPressed)));
            if (IsInContest)
            {
                if (keyboard.jKey.wasPressedThisFrame || keyboard.kKey.wasPressedThisFrame || keyboard.spaceKey.wasPressedThisFrame)
                    PushContest();
                return;
            }
            if (keyboard.qKey.wasPressedThisFrame) Combat.TryStartGuard();
            if (keyboard.qKey.wasReleasedThisFrame) Combat.ReleaseGuard();
            if (keyboard.jKey.wasPressedThisFrame || Mouse.current?.leftButton.wasPressedThisFrame == true)
                TryAttack(ComboInput.Light);
            if (keyboard.kKey.wasPressedThisFrame) TryAttack(ComboInput.Heavy);
            if (keyboard.leftShiftKey.wasPressedThisFrame) TryDash();
            if (keyboard.spaceKey.wasPressedThisFrame) TryDash(true);
            if (keyboard.hKey.wasPressedThisFrame) Combat.TryDrinkFlask();
            if (keyboard.gKey.wasPressedThisFrame) TryStartContest(opponent, false, throwing: true);
            if (keyboard.cKey.wasPressedThisFrame && opponent?.HasPendingAttack == true)
                TryStartContest(opponent, true);
            if (keyboard.eKey.wasPressedThisFrame) TrySkillAt(0);
            if (keyboard.rKey.wasPressedThisFrame && !SkipUltimateCloseUp()) TryUltimate();
            if (keyboard.fKey.wasPressedThisFrame) TryRise();
        }

        private static float Axis(bool positive, bool negative) => (positive ? 1 : 0) - (negative ? 1 : 0);
    }
}
