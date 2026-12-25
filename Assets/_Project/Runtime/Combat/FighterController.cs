using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.Animation;
using VAT.Core.Combat;
using VAT.Runtime.Animation;
using VAT.Runtime.Data;

namespace VAT.Runtime.Combat
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(CharacterController))]
    public sealed class FighterController : MonoBehaviour
    {
        [SerializeField] private FighterDataSO data;
        [SerializeField] private FighterAnimatorDriver animationDriver;
        [SerializeField] private bool readPlayerInput;
        [SerializeField] private FighterController opponent;
        [SerializeField] private Transform cameraReference;
        [SerializeField, Min(0)] private float dashSpeed = 11;
        [SerializeField, Min(0)] private float strikeRange = 3;
        [SerializeField, Min(0)] private float lightDamage = 10;
        [SerializeField, Min(0)] private float heavyDamage = 18;
        [SerializeField, Min(0)] private float chargePerHit = 20;
        [SerializeField, Min(0.01f)] private float recoverySeconds = 0.4f;

        private CharacterController body;
        private Vector3 moveDirection;
        private Vector3 dashDirection;
        private Vector3 planarSpeed;
        private float verticalSpeed;
        private float pendingDamage;
        private bool tickCombat = true;
        private bool sprint;
        private bool launched;
        private readonly ActionTiming timing = new ActionTiming();
        private ComboStrike currentStrike;
        private int animationAction;
        private float actionSeconds;

        public CombatStateMachine Combat { get; private set; }
        public ComboSystem Combo { get; private set; }
        public bool IsInUltimate => Combat?.State == CombatState.Ultimate;
        public bool HasHumanoidAnimation => animationDriver != null && animationDriver.IsReady;
        public event System.Action Parried;

        private void Awake()
        {
            body = GetComponent<CharacterController>();
            if (animationDriver == null) animationDriver = GetComponentInChildren<FighterAnimatorDriver>(true);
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

        public void BindCombat(CombatStateMachine combat, ComboSystem combo)
        {
            Combat = combat;
            Combo = combo;
            tickCombat = false;
            moveDirection = dashDirection = planarSpeed = Vector3.zero;
            verticalSpeed = 0;
            timing.Reset();
            ClearAction();
        }

        private void OnDisable()
        {
            if (Combat != null) EndRecovery();
            timing.Reset();
        }

        public void PlaceAt(Vector3 position)
        {
            var controller = body == null ? GetComponent<CharacterController>() : body;
            var wasEnabled = controller.enabled;
            controller.enabled = false;
            transform.position = position;
            controller.enabled = wasEnabled;
            verticalSpeed = 0;
            launched = false;
            planarSpeed = Vector3.zero;
        }

        private void Update()
        {
            var delta = Time.deltaTime;
            if (tickCombat) Combat.Tick(delta);
            if (timing.Active)
            {
                if (timing.Tick(delta)) Strike();
                if (!timing.Active) EndRecovery();
            }
            else timing.Tick(delta);

            if (readPlayerInput) PollInput();
            var buffered = timing.Peek();
            if (buffered != ActionInput.None && TryExecute(buffered)) timing.ClearBuffer();

            var state = Combat.State;
            if (Combat.IsStanding)
            {
                var face = opponent == null ? moveDirection : opponent.transform.position - transform.position;
                face.y = 0;
                if (face.sqrMagnitude > 0.001f)
                    transform.rotation = Quaternion.RotateTowards(transform.rotation, Quaternion.LookRotation(face), 900f * delta);
            }

            var localInput = transform.InverseTransformDirection(moveDirection);
            var allowed = Combat.IsFree ? HumanoidParameters.GroundVelocity(
                new System.Numerics.Vector2(localInput.x, localInput.z), sprint) : default;
            var target = transform.TransformDirection(new Vector3(allowed.X, 0, allowed.Y));
            planarSpeed = Combat.IsFree ? Vector3.MoveTowards(planarSpeed, target, 65f * delta) : Vector3.zero;
            var direction = planarSpeed;
            if (state == CombatState.Dash || state == CombatState.Dodge)
                direction = dashDirection * (dashSpeed * Mathf.Lerp(1f, .35f, timing.Phase));
            if (body.isGrounded && verticalSpeed < 0)
            {
                verticalSpeed = -2;
                launched = false;
            }
            if (state != CombatState.AirCombo || currentStrike != ComboStrike.AirLight)
                verticalSpeed += Physics.gravity.y * delta;
            body.Move((direction + Vector3.up * verticalSpeed) * delta);
            if (body.isGrounded && verticalSpeed <= 0 && Combat.State == CombatState.AirCombo &&
                currentStrike != ComboStrike.AirSlam)
                EndRecovery();

            if (HasHumanoidAnimation)
                animationDriver.Sample(transform.InverseTransformDirection(body.velocity), body.isGrounded && !launched, verticalSpeed,
                    delta, combat: Combat.State, strike: currentStrike, chainStep: Combo.LightCount,
                    drinking: Combat.IsDrinking, action: animationAction, actionSeconds: actionSeconds);
        }

        public void SetMove(Vector2 input, bool sprintHeld = false)
        {
            sprint = sprintHeld;
            var origin = cameraReference == null ? Vector3.forward : cameraReference.forward;
            var forward = Vector3.ProjectOnPlane(origin, Vector3.up).normalized;
            if (forward.sqrMagnitude < 0.001f) forward = Vector3.forward;
            var right = Vector3.Cross(Vector3.up, forward);
            moveDirection = Vector3.ClampMagnitude(right * input.x + forward * input.y, 1);
            Combat.SetMoving(moveDirection.sqrMagnitude > 0.001f);
        }

        public bool TryAttack(ComboInput input) => Request(input == ComboInput.Light ? ActionInput.Light : ActionInput.Heavy);

        public bool TryDash(bool dodge = false) => Request(dodge ? ActionInput.Dodge : ActionInput.Dash);

        private bool Request(ActionInput input)
        {
            if (TryExecute(input))
            {
                timing.ClearBuffer();
                return true;
            }
            if (Combat.IsStanding) timing.Buffer(input);
            return false;
        }

        private bool TryExecute(ActionInput input)
        {
            if (!Combat.IsFree && (!InCombo || !timing.CanCancel(input))) return false;
            if (input == ActionInput.Dash || input == ActionInput.Dodge)
            {
                if (!Combat.TryStartAction(input == ActionInput.Dodge ? CombatState.Dodge : CombatState.Dash)) return false;
                Combo.TryDashCancel();
                dashDirection = moveDirection.sqrMagnitude > 0.001f ? moveDirection.normalized : transform.forward;
                BeginRecovery(recoverySeconds * .55f);
                return true;
            }

            bool airborne = launched || (!body.isGrounded && verticalSpeed != 0);
            var state = airborne ? CombatState.AirCombo : CombatState.GroundCombo;
            if (!Combat.CanStartAction(state)) return false;
            var strike = Combo.Attack(input == ActionInput.Light ? ComboInput.Light : ComboInput.Heavy, airborne);
            if (strike == ComboStrike.None) return false;

            if (strike == ComboStrike.Launcher)
            {
                verticalSpeed = 5.5f;
                launched = true;
            }
            if (strike == ComboStrike.AirLight) verticalSpeed = 0;
            if (strike == ComboStrike.AirSlam) verticalSpeed = -8;
            Combat.TryStartAction(state);
            BeginRecovery(recoverySeconds, strike, input == ActionInput.Light ? lightDamage : heavyDamage);
            return true;
        }

        private bool InCombo => Combat.State == CombatState.GroundCombo || Combat.State == CombatState.AirCombo;
        private bool CanLinkSkill => Combat.IsFree || (InCombo && timing.CanCancel(ActionInput.Light));

        public bool TrySkill(SkillDataSO skill)
        {
            if (skill == null || !CanLinkSkill || !Combo.TrySpendEnergy(skill.EnergyCost))
                return false;
            Combat.TryStartAction(CombatState.Skill);
            timing.ClearBuffer();
            BeginRecovery(skill.RecoverySeconds, damage: skill.Damage);
            return true;
        }

        public bool TryUltimate()
        {
            if (!CanLinkSkill || !Combo.TryUltimate()) return false;
            Combat.TryStartAction(CombatState.Ultimate);
            timing.ClearBuffer();
            BeginRecovery(recoverySeconds * 2, damage: heavyDamage * 2);
            return true;
        }

        public HitResult ReceiveHit(float damage, float guardDamage)
        {
            var result = Combat.ReceiveHit(damage, guardDamage);
            if (result == HitResult.Hit || result == HitResult.PerfectParry || result == HitResult.Knockdown)
            {
                launched = false;
                Combo.ResetChain();
                timing.ClearBuffer();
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

        private void Strike()
        {
            var damage = pendingDamage;
            pendingDamage = 0;
            if (damage <= 0 || opponent == null || opponent.Combat == null ||
                (opponent.transform.position - transform.position).sqrMagnitude > strikeRange * strikeRange) return;
            var result = opponent.ReceiveHit(damage, damage);
            if (result == HitResult.PerfectParry) Parried?.Invoke();
            if (result == HitResult.Hit || result == HitResult.Knockdown)
            {
                Combo.GainEnergy(chargePerHit);
                if (!IsInUltimate) Combo.GainGauge(chargePerHit);
            }
        }

        private void EndRecovery()
        {
            ClearAction();
            Combat.FinishAction();
            Combo.ResetChain();
        }

        private void ClearAction()
        {
            timing.Begin(0, false);
            pendingDamage = actionSeconds = 0;
            currentStrike = ComboStrike.None;
        }

        private void BeginRecovery(float seconds, ComboStrike strike = ComboStrike.None, float damage = 0)
        {
            actionSeconds = Mathf.Max(.01f, seconds);
            timing.Begin(actionSeconds, damage > 0);
            pendingDamage = damage;
            currentStrike = strike;
            animationAction++;
        }

        private void PollInput()
        {
            var keyboard = Keyboard.current;
            if (keyboard == null) return;
            SetMove(new Vector2(Axis(keyboard.dKey.isPressed, keyboard.aKey.isPressed),
                Axis(keyboard.wKey.isPressed, keyboard.sKey.isPressed)), keyboard.leftCtrlKey.isPressed);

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
