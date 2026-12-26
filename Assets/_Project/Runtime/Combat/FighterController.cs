using System;
using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.Combat;
using VAT.Runtime.Characters;
using VAT.Runtime.Data;

namespace VAT.Runtime.Combat
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(CharacterController))]
    public sealed class FighterController : MonoBehaviour
    {
        [SerializeField] private FighterDataSO data;
        [SerializeField] private Animator animator;
        [SerializeField] private VatCharacterAnimator character;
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
        private Vector3 moveDirection;
        private Vector3 dashDirection;
        private float verticalSpeed;
        private float recovery;
        private float pendingDamage;
        private float hitDelay;
        private bool tickCombat = true;

        private static readonly int StateParameter = Animator.StringToHash("CombatState");
        private static readonly int GroundedParameter = Animator.StringToHash("Grounded");
        private static readonly int StrikeParameter = Animator.StringToHash("Strike");
        private static readonly int ActionParameter = Animator.StringToHash("Action");

        public CombatStateMachine Combat { get; private set; }
        public ComboSystem Combo { get; private set; }
        public bool IsInUltimate => Combat?.State == CombatState.Ultimate;
        public bool HasClips => character != null && character.HasController;

        /// <summary>Resultado de cada golpe no instante do impacto.</summary>
        public event Action<HitResult> Struck;

        private void Awake()
        {
            body = GetComponent<CharacterController>();
            if (animator == null) animator = GetComponent<Animator>();
            Combat ??= new CombatStateMachine(data == null ? 100 : data.MaxHealth,
                data == null ? 30 : data.MaxGuard, data == null ? 0 : data.ExtraFlaskCharges);
            Combo ??= new ComboSystem();
        }

        public void Configure(FighterController target, Transform view, bool playerControlled)
        {
            opponent = target;
            cameraReference = view;
            readPlayerInput = playerControlled;
        }

        /// <summary>Anima com os clipes do esqueleto mestre; o impacto segue o quadro de contato do clipe.</summary>
        public void BindAnimator(VatCharacterAnimator driver) => character = driver;

        public void BindCombat(CombatStateMachine combat, ComboSystem combo)
        {
            Combat = combat;
            Combo = combo;
            tickCombat = false;
            moveDirection = dashDirection = Vector3.zero;
            verticalSpeed = recovery = pendingDamage = hitDelay = 0;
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
            if (tickCombat) Combat.Tick(delta);
            if (hitDelay > 0)
            {
                hitDelay -= delta;
                if (hitDelay <= 0) Strike();
            }
            if (recovery > 0)
            {
                recovery -= delta;
                if (recovery <= 0) EndRecovery();
            }

            if (readPlayerInput) PollInput();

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
            if (HasClips) Animate();
        }

        // Sair de cena cancela o golpe que ainda não chegou ao contato.
        private void OnDisable() => pendingDamage = hitDelay = 0;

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
            // Encadear antes do contato não descarta o golpe anterior.
            if (hitDelay > 0) Strike();
            if (!Combat.CanStartAction(state)) return false;

            if (strike == ComboStrike.Launcher) verticalSpeed = 5.5f;
            if (strike == ComboStrike.AirSlam) verticalSpeed = -8;
            Combat.TryStartAction(strike == ComboStrike.AirLight || strike == ComboStrike.AirSlam
                ? CombatState.AirCombo : state);
            BeginRecovery(recoverySeconds, strike, input == ComboInput.Light ? lightDamage : heavyDamage);
            return true;
        }

        public bool TryDash(bool dodge = false)
        {
            if (!Combat.TryStartAction(dodge ? CombatState.Dodge : CombatState.Dash)) return false;
            Combo.TryDashCancel();
            dashDirection = moveDirection.sqrMagnitude > 0.001f ? moveDirection.normalized : transform.forward;
            BeginRecovery(recoverySeconds * 0.5f);
            return true;
        }

        public bool TrySkill(SkillDataSO skill)
        {
            if (skill == null || !Combat.CanStartAction(CombatState.Skill) || !Combo.TrySpendEnergy(skill.EnergyCost))
                return false;
            if (hitDelay > 0) Strike();
            Combat.TryStartAction(CombatState.Skill);
            BeginRecovery(skill.RecoverySeconds, damage: skill.Damage);
            return true;
        }

        public bool TryUltimate()
        {
            if (!Combat.CanStartAction(CombatState.Ultimate) || !Combo.TryUltimate()) return false;
            if (hitDelay > 0) Strike();
            Combat.TryStartAction(CombatState.Ultimate);
            BeginRecovery(recoverySeconds * 2, damage: heavyDamage * 2);
            return true;
        }

        public HitResult ReceiveHit(float damage, float guardDamage)
        {
            var result = Combat.ReceiveHit(damage, guardDamage);
            if (result == HitResult.Hit || result == HitResult.PerfectParry || result == HitResult.Knockdown)
            {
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
            pendingDamage = hitDelay = 0;
            if (damage <= 0 || opponent == null || opponent.Combat == null ||
                (opponent.transform.position - transform.position).sqrMagnitude > strikeRange * strikeRange) return;
            var result = opponent.ReceiveHit(damage, damage);
            if (result == HitResult.Hit || result == HitResult.Knockdown)
            {
                Combo.GainEnergy(chargePerHit);
                if (!IsInUltimate) Combo.GainGauge(chargePerHit);
            }
            Struck?.Invoke(result);
        }

        public void EndRecovery()
        {
            recovery = pendingDamage = hitDelay = 0;
            Combat.FinishAction();
            Combo.ResetChain();
        }

        private bool HasAnimator => animator != null && animator.runtimeAnimatorController != null;

        private void BeginRecovery(float seconds, ComboStrike strike = ComboStrike.None, float damage = 0)
        {
            recovery = seconds;
            pendingDamage = damage;
            hitDelay = 0;
            if (HasClips)
            {
                PlayAction(seconds, strike);
            }
            else if (HasAnimator)
            {
                animator.SetInteger(StrikeParameter, (int)strike);
                animator.SetTrigger(ActionParameter);
            }
            else
            {
                Strike();
            }
        }

        private void PlayAction(float window, ComboStrike strike)
        {
            var clip = CombatAnimationCatalog.ForAction(Combat.State, strike, Combo.LightCount);
            if (clip == null) return;
            var rate = CombatAnimationCatalog.Rate(clip, window);
            character.Play(clip.Name, rate, true);
            if (pendingDamage <= 0) return;
            hitDelay = clip.Contact / rate;
            if (hitDelay <= 0) Strike();
        }

        private void Animate()
        {
            var state = Combat.State;
            if (CombatAnimationCatalog.IsAction(state)) return;
            var airborne = !body.isGrounded && (verticalSpeed > 0 || verticalSpeed < -3);
            if (state == CombatState.Move && !airborne)
            {
                // Os lutadores encaram o oponente: ao recuar, a corrida toca ao contrário.
                var speed = moveDirection.magnitude * moveSpeed;
                var backwards = Vector3.Dot(moveDirection.normalized, transform.forward) < -.3f;
                var rate = Mathf.Max(1, speed / CombatAnimationCatalog.RunSpeed);
                character.Locomote(Mathf.Min(speed, CombatAnimationCatalog.RunSpeed), backwards ? -rate : rate);
                return;
            }

            var clip = CombatAnimationCatalog.ForStance(state, airborne);
            character.Play(clip.Name,
                offset: clip == CombatAnimationCatalog.Jump ? CombatAnimationCatalog.AirborneOffset : 0);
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
