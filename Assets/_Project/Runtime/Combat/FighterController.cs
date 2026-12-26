using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.Combat;
using VAT.Core.Skills;
using VAT.Runtime.Data;
using VAT.Runtime.Skills;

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

        private CharacterController body;
        private SkillAnimationDirector skillDirector;
        private float catalogDamagePerCue;
        private float skillInvulnerabilityRemaining;
        private Vector3 moveDirection;
        private Vector3 dashDirection;
        private float verticalSpeed;
        private float recovery;
        private float pendingDamage;
        private bool tickCombat = true;

        private static readonly int StateParameter = Animator.StringToHash("CombatState");
        private static readonly int GroundedParameter = Animator.StringToHash("Grounded");
        private static readonly int StrikeParameter = Animator.StringToHash("Strike");
        private static readonly int ActionParameter = Animator.StringToHash("Action");

        public CombatStateMachine Combat { get; private set; }
        public ComboSystem Combo { get; private set; }
        public bool IsInUltimate => Combat?.State == CombatState.Ultimate;

        private void Awake()
        {
            body = GetComponent<CharacterController>();
            skillDirector = GetComponent<SkillAnimationDirector>();
            if (animator == null) animator = GetComponent<Animator>();
            Combat ??= new CombatStateMachine(data == null ? 100 : data.MaxHealth,
                data == null ? 30 : data.MaxGuard, data == null ? 0 : data.ExtraFlaskCharges);
            Combo ??= new ComboSystem();
        }

        private void OnEnable()
        {
            if (skillDirector == null) return;
            skillDirector.EventTriggered += OnSkillCue;
            skillDirector.PlaybackEnded += OnSkillEnded;
        }

        private void OnDisable()
        {
            skillInvulnerabilityRemaining = 0;
            if (skillDirector == null) return;
            skillDirector.Interrupt();
            skillDirector.EventTriggered -= OnSkillCue;
            skillDirector.PlaybackEnded -= OnSkillEnded;
        }

        public void Configure(FighterController target, Transform view, bool playerControlled)
        {
            opponent = target;
            cameraReference = view;
            readPlayerInput = playerControlled;
        }

        public void BindCombat(CombatStateMachine combat, ComboSystem combo)
        {
            Combat = combat;
            Combo = combo;
            tickCombat = false;
            moveDirection = dashDirection = Vector3.zero;
            verticalSpeed = recovery = pendingDamage = 0;
            skillInvulnerabilityRemaining = 0;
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
            var delta = Time.deltaTime;
            skillInvulnerabilityRemaining = Mathf.Max(0, skillInvulnerabilityRemaining - delta);
            if (tickCombat) Combat.Tick(delta);
            if (recovery > 0)
            {
                recovery -= delta;
                if (recovery <= 0) EndRecovery();
            }

            if (readPlayerInput) PollInput();
            if (skillDirector?.Current != null) return;

            var state = Combat.State;
            var direction = Combat.IsFree ? moveDirection * moveSpeed : Vector3.zero;
            if (state == CombatState.Dash || state == CombatState.Dodge) direction = dashDirection * dashSpeed;
            if (body.isGrounded && verticalSpeed < 0) verticalSpeed = -2;
            verticalSpeed += Physics.gravity.y * delta;
            body.Move((direction + Vector3.up * verticalSpeed) * delta);

            if (Combat.IsStanding)
            {
                var face = opponent == null ? moveDirection : opponent.transform.position - transform.position;
                face.y = 0;
                if (face.sqrMagnitude > 0.001f) transform.rotation = Quaternion.LookRotation(face);
            }

            if (HasAnimator)
            {
                animator.SetInteger(StateParameter, (int)Combat.State);
                animator.SetBool(GroundedParameter, body.isGrounded);
            }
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
            bool airborne = !body.isGrounded && (verticalSpeed > 0 || Combat.State == CombatState.AirCombo);
            var state = airborne ? CombatState.AirCombo : CombatState.GroundCombo;
            if (!Combat.CanStartAction(state)) return false;
            var strike = Combo.Attack(input, airborne);
            if (strike == ComboStrike.None) return false;

            if (strike == ComboStrike.Launcher) verticalSpeed = 5.5f;
            if (strike == ComboStrike.AirSlam) verticalSpeed = -8;
            Combat.TryStartAction(strike == ComboStrike.AirLight || strike == ComboStrike.AirSlam
                ? CombatState.AirCombo : state);
            BeginRecovery(recoverySeconds, strike, input == ComboInput.Light ? lightDamage : heavyDamage);
            return true;
        }

        public bool TryDash(bool dodge = false)
        {
            if (dodge && skillDirector?.Current != null && !skillDirector.TryCancel(false)) return false;
            if (!Combat.TryStartAction(dodge ? CombatState.Dodge : CombatState.Dash)) return false;
            Combo.TryDashCancel();
            dashDirection = moveDirection.sqrMagnitude > 0.001f ? moveDirection.normalized : transform.forward;
            BeginRecovery(recoverySeconds * 0.5f);
            return true;
        }

        public bool TrySkill(SkillDataSO skill)
        {
            if (skill != null && skillDirector != null && SkillCatalog.TryGetById(skill.SkillId, out var spec))
                return TryCatalogSkill(spec, skill.EnergyCost, skill.Damage);
            if (skill == null || !Combat.CanStartAction(CombatState.Skill) || !Combo.TrySpendEnergy(skill.EnergyCost))
                return false;
            Combat.TryStartAction(CombatState.Skill);
            BeginRecovery(skill.RecoverySeconds, damage: skill.Damage);
            return true;
        }

        public bool TryCatalogSkill(SkillAnimationSpec spec) =>
            spec != null && TryCatalogSkill(spec, spec.EnergyCost,
                spec.Category == SkillCategory.Ultimate ? heavyDamage * 2 : heavyDamage);

        private bool TryCatalogSkill(SkillAnimationSpec spec, float energy, float damage)
        {
            var ultimate = spec.Category == SkillCategory.Ultimate;
            var action = ultimate ? CombatState.Ultimate : CombatState.Skill;
            if (skillDirector == null || !skillDirector.SupportsSkill(spec.Id) ||
                (ultimate ? Combo.Gauge < Combo.MaxGauge : Combo.Energy < energy)) return false;
            if (skillDirector.Current != null && !skillDirector.TryCancel(true)) return false;
            if (!Combat.CanStartAction(action) || !skillDirector.CanPlay(spec.Id)) return false;
            if (ultimate ? !Combo.TryUltimate() : !Combo.TrySpendEnergy(energy)) return false;

            Combat.TryStartAction(action);
            recovery = pendingDamage = verticalSpeed = 0;
            var hits = 0;
            foreach (var cue in spec.Events)
                if (cue.Kind == TimelineEventKind.DamageBox) hits++;
            catalogDamagePerCue = hits == 0 ? 0 : damage / hits;
            return skillDirector.TryPlay(spec.Id);
        }

        private void OnSkillCue(SkillAnimationSpec _, SkillTimelineEvent cue)
        {
            if (cue.Kind == TimelineEventKind.DamageBox) ApplyStrike(catalogDamagePerCue);
            else if (cue.Kind == TimelineEventKind.Invulnerability)
                skillInvulnerabilityRemaining = Mathf.Max(skillInvulnerabilityRemaining, cue.DurationSeconds);
        }

        private void OnSkillEnded(SkillAnimationSpec _, bool cancelled)
        {
            skillInvulnerabilityRemaining = 0;
            catalogDamagePerCue = 0;
            if (Combat.State == CombatState.Skill || Combat.State == CombatState.Ultimate) EndRecovery();
        }

        public bool TryUltimate()
        {
            if (!Combat.CanStartAction(CombatState.Ultimate) || !Combo.TryUltimate()) return false;
            Combat.TryStartAction(CombatState.Ultimate);
            BeginRecovery(recoverySeconds * 2, damage: heavyDamage * 2);
            return true;
        }

        public HitResult ReceiveHit(float damage, float guardDamage)
        {
            if (skillInvulnerabilityRemaining > 0) return HitResult.Ignored;
            var result = Combat.ReceiveHit(damage, guardDamage);
            if (result == HitResult.Hit || result == HitResult.PerfectParry || result == HitResult.Knockdown)
            {
                skillDirector?.Interrupt();
                Combo.ResetChain();
                BeginRecovery(recoverySeconds);
            }
            return result;
        }

        public bool TryRise()
        {
            if (!Combat.TryRise()) return false;
            BeginRecovery(recoverySeconds);
            return true;
        }

        public void Strike()
        {
            var damage = pendingDamage;
            pendingDamage = 0;
            ApplyStrike(damage);
        }

        private void ApplyStrike(float damage)
        {
            if (damage <= 0 || opponent == null || opponent.Combat == null ||
                (opponent.transform.position - transform.position).sqrMagnitude > strikeRange * strikeRange) return;
            var result = opponent.ReceiveHit(damage, damage);
            if (result == HitResult.Hit || result == HitResult.Knockdown)
            {
                Combo.GainEnergy(chargePerHit);
                if (!IsInUltimate) Combo.GainGauge(chargePerHit);
            }
        }

        public void EndRecovery()
        {
            recovery = pendingDamage = 0;
            Combat.FinishAction();
            Combo.ResetChain();
        }

        private bool HasAnimator => animator != null && animator.runtimeAnimatorController != null;

        private void BeginRecovery(float seconds, ComboStrike strike = ComboStrike.None, float damage = 0)
        {
            recovery = seconds;
            pendingDamage = damage;
            if (HasAnimator)
            {
                animator.SetInteger(StrikeParameter, (int)strike);
                animator.SetTrigger(ActionParameter);
            }
            else
            {
                Strike();
            }
        }

        private void PollInput()
        {
            var keyboard = Keyboard.current;
            if (keyboard == null) return;
            SetMove(new Vector2(Axis(keyboard.dKey.isPressed, keyboard.aKey.isPressed),
                Axis(keyboard.wKey.isPressed, keyboard.sKey.isPressed)));

            if (keyboard.qKey.wasPressedThisFrame) Combat.TryStartGuard();
            if (keyboard.qKey.wasReleasedThisFrame) Combat.ReleaseGuard();
            if (keyboard.jKey.wasPressedThisFrame || Mouse.current?.leftButton.wasPressedThisFrame == true)
                TryAttack(ComboInput.Light);
            if (keyboard.kKey.wasPressedThisFrame) TryAttack(ComboInput.Heavy);
            if (keyboard.leftShiftKey.wasPressedThisFrame) TryDash();
            if (keyboard.spaceKey.wasPressedThisFrame) TryDash(true);
            if (keyboard.hKey.wasPressedThisFrame) Combat.TryDrinkFlask();
            if (keyboard.eKey.wasPressedThisFrame && data != null && data.Skills?.Length > 0) TrySkill(data.Skills[0]);
            if (keyboard.rKey.wasPressedThisFrame) TryUltimate();
            if (keyboard.fKey.wasPressedThisFrame) TryRise();
        }

        private static float Axis(bool positive, bool negative) => (positive ? 1 : 0) - (negative ? 1 : 0);
    }
}
