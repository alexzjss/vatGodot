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

        private CharacterController body;
        private Vector3 moveDirection;
        private Vector3 dashDirection;
        private float verticalSpeed;
        private float jumpStartup;
        private bool sprintHeld;
        private float recovery;
        private float pendingDamage;
        private bool tickCombat = true;
        private MikhailMotion motion;
        private ComboInput? bufferedAttack;
        private float comboGrace;
        private bool comboCanContinue;
        private float silverUntil;
        private bool trainingControls;
        private bool allowMouseAttack;
        internal bool IsSilver => Time.time < silverUntil;
        private readonly float[] nextSkill = new float[6];
        private static readonly float[] SkillCooldowns = { 4, 3, 8, 10, 8, 18 };
        private static readonly float[] SkillDamage = { 22, 18, 32, 40, 28, 0 };
        private static readonly float[] SkillRange = { 7.2f, 8, 3.4f, 16, 5.5f, 0 };

        private static readonly int StateParameter = Animator.StringToHash("CombatState");
        private static readonly int GroundedParameter = Animator.StringToHash("Grounded");
        private static readonly int StrikeParameter = Animator.StringToHash("Strike");
        private static readonly int ActionParameter = Animator.StringToHash("Action");

        public CombatStateMachine Combat { get; private set; }
        public ComboSystem Combo { get; private set; }
        public bool IsInUltimate => Combat?.State == CombatState.Ultimate;
        public bool HasBasicMotion => motion != null;
        public bool HasMikhailSkills => motion != null && motion.HasSkills;

        private void Awake()
        {
            body = GetComponent<CharacterController>();
            motion = GetComponent<MikhailMotion>();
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

        internal void ConfigureTrainingInput(FighterController target, Transform view, bool playerControlled, bool mouseAttack)
        {
            Configure(target, view, playerControlled);
            if (!playerControlled && trainingControls) Combat.ReleaseGuard();
            trainingControls = true;
            allowMouseAttack = mouseAttack;
        }

        public void BindCombat(CombatStateMachine combat, ComboSystem combo)
        {
            Combat = combat;
            Combo = combo;
            tickCombat = false;
            moveDirection = dashDirection = Vector3.zero;
            verticalSpeed = recovery = pendingDamage = 0;
            jumpStartup = 0;
            sprintHeld = false;
            bufferedAttack = null;
            comboGrace = silverUntil = 0;
            comboCanContinue = false;
            System.Array.Clear(nextSkill, 0, nextSkill.Length);
            if (motion != null) motion.ReturnToMovement();
        }

        public void PlaceAt(Vector3 position)
        {
            var controller = body == null ? GetComponent<CharacterController>() : body;
            var wasEnabled = controller.enabled;
            controller.enabled = false;
            transform.position = position;
            controller.enabled = wasEnabled;
            verticalSpeed = 0;
            jumpStartup = 0;
        }

        private void Update()
        {
            var delta = Time.deltaTime;
            if (tickCombat) Combat.Tick(delta);
            if (comboGrace > 0)
            {
                comboGrace -= delta;
                if (comboGrace <= 0) Combo.ResetChain();
            }
            if (recovery > 0)
            {
                recovery -= delta;
                if (recovery <= 0)
                {
                    var queued = bufferedAttack;
                    bufferedAttack = null;
                    EndRecovery();
                    if (queued.HasValue) TryAttack(queued.Value);
                }
            }

            if (readPlayerInput) PollInput();

            var state = Combat.State;
            if (jumpStartup > 0)
            {
                jumpStartup = Mathf.Max(0, jumpStartup - delta);
                if (!Combat.IsFree) jumpStartup = 0;
                else if (jumpStartup == 0) verticalSpeed = 5.1f;
            }
            var direction = Combat.IsFree && jumpStartup == 0 && motion?.IsLanding != true
                ? moveDirection * moveSpeed * (sprintHeld ? 1.46f : 1) * (IsSilver ? 1.34f : 1)
                : Vector3.zero;
            if (state == CombatState.Dash || state == CombatState.Dodge) direction = dashDirection * dashSpeed;
            if (body.isGrounded && verticalSpeed < 0) verticalSpeed = -2;
            verticalSpeed += Physics.gravity.y * delta;
            var beforeMove = transform.position;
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
            if (motion != null && delta > 0)
            {
                var velocity = Vector3.ProjectOnPlane((transform.position - beforeMove) / delta, Vector3.up);
                motion.Move(velocity, !body.isGrounded,
                    state == CombatState.Guard, state is CombatState.Knockdown or CombatState.Dead);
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

        public void SetSprint(bool value) => sprintHeld = value;

        public bool TryAttack(ComboInput input)
        {
            if (motion != null && recovery > 0)
            {
                if (recovery < .2f && (Combat.State == CombatState.GroundCombo || Combat.State == CombatState.AirCombo))
                    bufferedAttack = input;
                return false;
            }
            bool airborne = !body.isGrounded && (motion != null || verticalSpeed > 0 || Combat.State == CombatState.AirCombo);
            var state = airborne ? CombatState.AirCombo : CombatState.GroundCombo;
            if (!Combat.CanStartAction(state)) return false;
            var strike = Combo.Attack(input, airborne);
            if (strike == ComboStrike.None) return false;

            if (strike == ComboStrike.Launcher) verticalSpeed = 5.5f;
            if (strike == ComboStrike.AirSlam) verticalSpeed = -8;
            Combat.TryStartAction(strike == ComboStrike.AirLight || strike == ComboStrike.AirSlam
                ? CombatState.AirCombo : state);
            comboGrace = 0;
            string clip = airborne ? "Attack_Air" : input == ComboInput.Light
                ? "Attack_Light_" + Combo.LightCount : "Attack_Heavy";
            BeginRecovery(recoverySeconds, strike, input == ComboInput.Light ? lightDamage : heavyDamage, clip);
            return true;
        }

        public bool TryJump()
        {
            if (!body.isGrounded || !Combat.IsFree || jumpStartup > 0) return false;
            jumpStartup = motion != null ? motion.BeginJump() : 0;
            if (jumpStartup == 0) verticalSpeed = 5.1f;
            return true;
        }

        public bool TryDash(bool dodge = false)
        {
            if (!Combat.TryStartAction(dodge ? CombatState.Dodge : CombatState.Dash)) return false;
            Combo.TryDashCancel();
            bufferedAttack = null;
            dashDirection = moveDirection.sqrMagnitude > 0.001f ? moveDirection.normalized : transform.forward;
            var local = transform.InverseTransformDirection(dashDirection);
            string dash = Mathf.Abs(local.x) > Mathf.Abs(local.z)
                ? (local.x > 0 ? "Dash_Side" : "Dash_Side_Left")
                : (local.z < 0 ? "Dash_Back" : "Dash_Forward");
            BeginRecovery(recoverySeconds * 0.5f, clip: dash);
            return true;
        }

        public bool TryMikhailSkill(int index)
        {
            if (!HasMikhailSkills || index < 0 || index >= SkillCooldowns.Length || Time.time < nextSkill[index] ||
                recovery > 0 || !Combat.TryStartAction(CombatState.Skill)) return false;
            Combo.ResetChain();
            nextSkill[index] = Time.time + SkillCooldowns[index];
            BeginRecovery(recoverySeconds, damage: SkillDamage[index], clip: MikhailMotion.SkillNames[index]);
            return true;
        }

        internal void ClearSkillCooldowns() => System.Array.Clear(nextSkill, 0, nextSkill.Length);

        internal float SkillCooldownLeft(int index) => Mathf.Max(0, nextSkill[index] - Time.time);

        internal void ResetTrainingDummy(Vector3 position)
        {
            Combat.StartFight();
            BindCombat(Combat, new ComboSystem());
            tickCombat = true;
            PlaceAt(position);
        }

        public bool TrySkill(SkillDataSO skill)
        {
            if (skill == null || !Combat.CanStartAction(CombatState.Skill) || !Combo.TrySpendEnergy(skill.EnergyCost))
                return false;
            Combat.TryStartAction(CombatState.Skill);
            BeginRecovery(skill.RecoverySeconds, damage: skill.Damage);
            return true;
        }

        public bool TryUltimate()
        {
            if (!Combat.CanStartAction(CombatState.Ultimate) || !Combo.TryUltimate()) return false;
            Combat.TryStartAction(CombatState.Ultimate);
            BeginRecovery(recoverySeconds * 2, damage: heavyDamage * 2,
                clip: HasMikhailSkills ? "Canhão_de_Aura" : null);
            return true;
        }

        public HitResult ReceiveHit(float damage, float guardDamage)
        {
            bool guarding = Combat.State == CombatState.Guard;
            var result = Combat.ReceiveHit(damage, guardDamage);
            if (result == HitResult.Hit || result == HitResult.PerfectParry || result == HitResult.Knockdown)
            {
                Combo.ResetChain();
                bufferedAttack = null;
                BeginRecovery(recoverySeconds, clip: result switch
                {
                    HitResult.PerfectParry => "Parry",
                    HitResult.Knockdown => "Knockdown",
                    _ => guarding && Combat.Guard == 0 ? "Stagger" : "Hit_React"
                });
            }
            return result;
        }

        public bool TryRise()
        {
            if (!Combat.TryRise()) return false;
            BeginRecovery(recoverySeconds, clip: "Knockdown_Getup");
            return true;
        }

        public void Strike()
        {
            var damage = pendingDamage;
            pendingDamage = 0;
            ApplyDamage(damage, strikeRange);
        }

        internal void ResolveMikhailImpact(string clip)
        {
            var skill = System.Array.IndexOf(MikhailMotion.SkillNames, clip);
            if (skill < 0)
            {
                Strike();
                return;
            }

            var damage = pendingDamage;
            pendingDamage = 0;
            if (skill == 5) silverUntil = Time.time + 15;
            if (skill == 0) motion.EmitTakeoff(transform.forward);
            if (skill == 0 && opponent != null &&
                (opponent.transform.position - transform.position).sqrMagnitude <= SkillRange[0] * SkillRange[0])
            {
                const float offset = 1.2f;
                var start = transform.position;
                var target = opponent.transform.position;
                target.y = start.y;
                var destination = target + transform.forward * offset;
                if (HasHoundPathTo(destination) && HasRoomAt(destination))
                {
                    PlaceAt(destination);
                    transform.rotation = Quaternion.LookRotation(-transform.forward);
                    motion.ResetBladeTrail();
                }
                else
                {
                    var targetFront = Vector3.MoveTowards(target, start, opponent.body.radius);
                    if (!HasHoundPathTo(targetFront))
                    {
                        return;
                    }
                    body.Move(Vector3.MoveTowards(target, start, offset) - start);
                }
            }
            motion.EmitWind(skill, transform.forward, opponent == null ? transform.position : opponent.transform.position);
            ApplyDamage(damage, skill == 0 ? strikeRange : SkillRange[skill], skill == 0);
        }

        private bool HasRoomAt(Vector3 position)
        {
            GetBodyCapsule(position, out var bottom, out var top, out var radius);
            foreach (var collider in Physics.OverlapCapsule(bottom, top, radius,
                Physics.AllLayers, QueryTriggerInteraction.Ignore))
                if (BlocksBody(collider))
                    return false;
            return true;
        }

        private bool HasHoundPathTo(Vector3 destination)
        {
            var travel = destination - transform.position;
            float distance = travel.magnitude;
            if (distance <= .001f) return true;
            GetBodyCapsule(transform.position, out var bottom, out var top, out var radius);
            foreach (var hit in Physics.CapsuleCastAll(bottom, top, radius, travel / distance, distance,
                Physics.AllLayers, QueryTriggerInteraction.Ignore))
                if (BlocksBody(hit.collider) && hit.collider.GetComponentInParent<FighterController>() == null)
                    return false;
            return true;
        }

        private void GetBodyCapsule(Vector3 position, out Vector3 bottom, out Vector3 top, out float radius)
        {
            var center = transform.TransformPoint(body.center) + position - transform.position;
            var segment = transform.up * Mathf.Max(0, body.height * .5f - body.radius);
            bottom = center - segment;
            top = center + segment;
            radius = Mathf.Max(.01f, body.radius - body.skinWidth);
        }

        private bool BlocksBody(Collider collider) => collider != body &&
            !Physics.GetIgnoreLayerCollision(gameObject.layer, collider.gameObject.layer);

        private void ApplyDamage(float damage, float range, bool behind = false)
        {
            if (damage <= 0 || opponent == null || opponent.Combat == null ||
                (opponent.transform.position - transform.position).sqrMagnitude > range * range) return;
            if (motion != null && !behind &&
                Vector3.Dot(transform.forward, opponent.transform.position - transform.position) < 0) return;
            if (IsSilver) damage *= 1.4f;
            var result = opponent.ReceiveHit(damage, damage);
            if (result == HitResult.Hit || result == HitResult.Knockdown)
            {
                Combo.GainEnergy(chargePerHit);
                if (!IsInUltimate) Combo.GainGauge(chargePerHit);
            }
        }

        public void EndRecovery()
        {
            bool chain = Combat.State == CombatState.GroundCombo || Combat.State == CombatState.AirCombo;
            recovery = pendingDamage = 0;
            Combat.FinishAction();
            if (motion != null) motion.ReturnToMovement();
            if (chain && motion != null && comboCanContinue && Combo.LightCount < 4) comboGrace = .34f;
            else Combo.ResetChain();
            comboCanContinue = false;
        }

        private bool HasAnimator => motion == null && animator != null && animator.runtimeAnimatorController != null;

        private void BeginRecovery(float seconds, ComboStrike strike = ComboStrike.None, float damage = 0, string clip = null)
        {
            recovery = seconds;
            pendingDamage = damage;
            comboCanContinue = strike == ComboStrike.Light || strike == ComboStrike.AirLight || strike == ComboStrike.Launcher;
            if (motion != null)
            {
                if (clip != null)
                {
                    var duration = motion.Act(clip);
                    if (duration > 0)
                    {
                        recovery = duration;
                        return;
                    }
                }
                motion.ReturnToMovement();
            }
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
            SetSprint(keyboard.leftCtrlKey.isPressed);

            var mouse = Mouse.current;
            if (trainingControls)
            {
                bool guard = keyboard.qKey.isPressed || keyboard.eKey.isPressed;
                if (guard && Combat.IsFree) Combat.TryStartGuard();
                if (!guard && Combat.State == CombatState.Guard) Combat.ReleaseGuard();
                if (moveDirection.sqrMagnitude > .001f || guard) motion?.StopPreview();
            }
            else
            {
                if (keyboard.qKey.wasPressedThisFrame) Combat.TryStartGuard();
                if (keyboard.qKey.wasReleasedThisFrame) Combat.ReleaseGuard();
            }
            if (keyboard.jKey.wasPressedThisFrame || ((!trainingControls || allowMouseAttack) &&
                mouse?.leftButton.wasPressedThisFrame == true))
                TryAttack(ComboInput.Light);
            if (keyboard.kKey.wasPressedThisFrame ||
                (trainingControls && allowMouseAttack && mouse?.rightButton.wasPressedThisFrame == true))
                TryAttack(ComboInput.Heavy);
            if (keyboard.leftShiftKey.wasPressedThisFrame) TryDash();
            if (keyboard.spaceKey.wasPressedThisFrame)
            {
                if (HasBasicMotion || trainingControls) TryJump();
                else TryDash(true);
            }
            if (keyboard.hKey.wasPressedThisFrame) Combat.TryDrinkFlask();
            if (!trainingControls && keyboard.eKey.wasPressedThisFrame && data != null && data.Skills?.Length > 0)
                TrySkill(data.Skills[0]);
            if (keyboard.rKey.wasPressedThisFrame) TryUltimate();
            if (keyboard.fKey.wasPressedThisFrame) TryRise();
        }

        private static float Axis(bool positive, bool negative) => (positive ? 1 : 0) - (negative ? 1 : 0);
    }
}
