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
        private TrioTechniqueMotion technique;
        private ComboInput? bufferedAttack;
        private float comboGrace;
        private bool comboCanContinue;
        private float silverUntil;
        private bool trainingControls;
        private bool allowMouseAttack;
        internal bool IsSilver => Time.time < silverUntil;
        private readonly float[] nextSkill = new float[5];
        private static readonly float[] SkillCooldowns = { 4, 3, 10, 8, 18 };
        private static readonly float[] SkillDamage = { 22, 18, 40, 28, 0 };
        private static readonly float[] SkillRange = { 7.2f, 8, 16, 5.5f, 0 };
        private bool houndBlocked;
        private Transform heldVisual;

        private static readonly int StateParameter = Animator.StringToHash("CombatState");
        private static readonly int GroundedParameter = Animator.StringToHash("Grounded");
        private static readonly int StrikeParameter = Animator.StringToHash("Strike");
        private static readonly int ActionParameter = Animator.StringToHash("Action");

        public CombatStateMachine Combat { get; private set; }
        public ComboSystem Combo { get; private set; }
        public bool IsInUltimate => Combat?.State == CombatState.Ultimate;
        public bool HasBasicMotion => motion != null;
        public bool HasMikhailSkills => motion != null && motion.HasSkills;
        public bool HasTechniquePose => technique?.Acting == true || heldVisual != null;
        public int SkillCount => technique?.SlotCount ?? (HasMikhailSkills ? MikhailMotion.SkillNames.Length : 0);
        internal FighterController SkillOpponent => opponent;

        public void PrepareSwap()
        {
            if (Combat.State == CombatState.Skill) EndRecovery();
        }

        private void Awake()
        {
            body = GetComponent<CharacterController>();
            motion = GetComponent<MikhailMotion>();
            technique = GetComponent<TrioTechniqueMotion>();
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
            technique?.ResetFight();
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
            if (recovery > 0 && technique?.Acting != true)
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
                ? moveDirection * moveSpeed * (sprintHeld ? 1.46f : 1) * (IsSilver ? 1.34f : 1) *
                    (technique?.RunScale ?? 1)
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
            if (motion != null && delta > 0 && !HasTechniquePose)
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

        public bool TryTechnique(int index)
        {
            if (technique != null)
            {
                if (recovery > 0 || !technique.TrySlot(index, moveDirection)) return false;
                motion?.BeginProceduralTechnique();
                Combat.TryStartAction(CombatState.Skill);
                recovery = technique.Duration;
                return true;
            }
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
            bufferedAttack = null;
            comboGrace = 0;
            if (technique != null)
            {
                motion?.BeginProceduralTechnique();
                pendingDamage = 0;
                comboCanContinue = false;
                recovery = technique.StartUltimate();
            }
            else BeginRecovery(recoverySeconds * 2, damage: heavyDamage * 2,
                clip: HasMikhailSkills ? MikhailMotion.Wakaze : null);
            return true;
        }

        public HitResult ReceiveHit(float damage, float guardDamage)
        {
            if (technique?.Avoiding == true || ((damage > 0 || guardDamage > 0) && technique?.TryAbsorb() == true))
                return HitResult.Ignored;
            bool guarding = Combat.State == CombatState.Guard;
            bool interrupt = technique?.Armored != true;
            var result = Combat.ReceiveHit(damage, guardDamage, interrupt: interrupt);
            if ((interrupt && result == HitResult.Hit) || result == HitResult.PerfectParry || result == HitResult.Knockdown)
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
            if (clip == MikhailMotion.Wakaze)
            {
                var power = pendingDamage;
                pendingDamage = 0;
                motion.ReleaseWakaze();
                ApplyDamage(power, 1.75f);
                return;
            }
            var skill = System.Array.IndexOf(MikhailMotion.SkillNames, clip);
            if (skill < 0)
            {
                Strike();
                return;
            }

            var damage = pendingDamage;
            pendingDamage = 0;
            if (clip == MikhailMotion.Silver) silverUntil = Time.time + 15;
            if (clip == MikhailMotion.Hound && houndBlocked) return;
            motion.EmitWind(clip, transform.forward, opponent == null ? transform.position : opponent.transform.position, damage);
            if (clip != MikhailMotion.Tornado)
                ApplyDamage(damage, clip == MikhailMotion.Hound ? strikeRange : SkillRange[skill], clip == MikhailMotion.Hound);
        }

        internal void ResolveTornado(Vector3 center, float damage)
        {
            if (opponent == null) return;
            const float radius = 1.65f;
            var offset = opponent.transform.position - center;
            if (Mathf.Abs(offset.y) <= radius && offset.x * offset.x + offset.z * offset.z <= radius * radius)
                DealDamage(damage);
        }

        internal bool TryFindGround(Vector3 point, out Vector3 ground)
        {
            ground = point;
            float nearest = float.PositiveInfinity;
            foreach (var hit in Physics.RaycastAll(point + Vector3.up * .5f, Vector3.down, Mathf.Infinity,
                Physics.AllLayers, QueryTriggerInteraction.Ignore))
            {
                if (hit.distance >= nearest || hit.normal.y < .5f || !BlocksBody(hit.collider) ||
                    hit.collider.GetComponentInParent<FighterController>() != null) continue;
                nearest = hit.distance;
                ground = hit.point;
            }
            return !float.IsPositiveInfinity(nearest);
        }

        internal void MoveMikhailForSkill(string clip)
        {
            if (clip == MikhailMotion.Wakaze)
            {
                motion.EmitWakazeRush(transform.forward);
                MoveTowardOpponent(2.6f, 1.18f);
                return;
            }
            houndBlocked = false;
            motion.EmitTakeoff(transform.forward);
            if (opponent != null &&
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
                        houndBlocked = true;
                        return;
                    }
                    body.Move(Vector3.MoveTowards(target, start, offset) - start);
                }
            }
        }

        internal void MoveTowardOpponent(float distance, float stop)
        {
            if (opponent == null) return;
            var delta = Vector3.ProjectOnPlane(opponent.transform.position - transform.position, Vector3.up);
            body.Move(delta.normalized * Mathf.Clamp(delta.magnitude - stop, 0, distance));
        }

        private bool HasRoomAt(Vector3 position, FighterController passThrough = null)
        {
            GetBodyCapsule(position, out var bottom, out var top, out var radius);
            foreach (var collider in Physics.OverlapCapsule(bottom, top, radius,
                Physics.AllLayers, QueryTriggerInteraction.Ignore))
                if (BlocksBody(collider) && (passThrough == null || collider.GetComponentInParent<FighterController>() != passThrough))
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

        internal bool TargetInReach(float range, bool forward = true) => opponent != null && opponent.Combat != null &&
            (opponent.transform.position - transform.position).sqrMagnitude <= range * range &&
            (!forward || Vector3.Dot(transform.forward, opponent.transform.position - transform.position) >= 0);

        internal bool ShiftSkill(Vector3 step, bool canHit)
        {
            var start = transform.position;
            var end = start;
            bool crossed = false;
            for (int sweep = 0; sweep < 2 && step.sqrMagnitude >= .000001f; sweep++)
            {
                var next = SweepSkillStep(end, step, out var wallNormal);
                if (!HasRoomAt(next, opponent)) break;
                if (canHit && !crossed && opponent != null)
                    crossed = SkillStepCrossesTarget(end, next, opponent.transform.position);
                var remaining = step - (next - end);
                end = next;
                if (wallNormal == Vector3.zero) break;
                step = Vector3.ProjectOnPlane(remaining, wallNormal);
            }
            if (end != start) PlaceAt(end);
            if (crossed) DealDamage(15);
            return crossed;
        }

        private Vector3 SweepSkillStep(Vector3 start, Vector3 step, out Vector3 wallNormal)
        {
            float length = step.magnitude;
            float distance = length;
            var direction = step / length;
            wallNormal = Vector3.zero;
            GetBodyCapsule(start, out var bottom, out var top, out var radius);
            foreach (var hit in Physics.CapsuleCastAll(bottom, top, radius, direction, distance,
                Physics.AllLayers, QueryTriggerInteraction.Ignore))
            {
                if (hit.distance >= distance || !BlocksBody(hit.collider) ||
                    (opponent != null && hit.collider.GetComponentInParent<FighterController>() == opponent))
                    continue;
                distance = hit.distance;
                wallNormal = Vector3.ProjectOnPlane(hit.normal, Vector3.up);
            }
            return start + direction * Mathf.Max(0, distance - (distance < length ? .001f : 0));
        }

        private static bool SkillStepCrossesTarget(Vector3 start, Vector3 end, Vector3 target)
        {
            var path = Vector3.ProjectOnPlane(end - start, Vector3.up);
            var toTarget = target - start;
            if (path.sqrMagnitude < .000001f) return false;
            var amount = Mathf.Clamp01(Vector3.Dot(toTarget, path) / path.sqrMagnitude);
            return (toTarget - amount * path).sqrMagnitude < 1.25f * 1.25f;
        }

        internal void MoveAcrossOpponent(float distance)
        {
            if (!TargetInReach(distance - .7f)) return;
            var direction = Vector3.ProjectOnPlane(opponent.transform.position - transform.position, Vector3.up).normalized;
            var destination = opponent.transform.position + direction * 1.2f;
            destination.y = transform.position.y;
            if (HasHoundPathTo(destination) && HasRoomAt(destination))
            {
                PlaceAt(destination);
                transform.rotation = Quaternion.LookRotation(-direction);
            }
            else MoveTowardOpponent(distance, 1.2f);
        }

        internal bool TrySkillHold(float seconds)
        {
            if (!Combat.IsFree || !Combat.TryStartAction(CombatState.Skill)) return false;
            BeginRecovery(seconds);
            heldVisual = transform.Find("Visual");
            return true;
        }

        internal void PoseSkillHold(Quaternion rotation)
        {
            if (heldVisual != null) heldVisual.localRotation = rotation;
        }

        internal void ReleaseSkillHold()
        {
            PoseSkillHold(Quaternion.identity);
            heldVisual = null;
            if (Combat.State == CombatState.Skill) EndRecovery();
        }

        internal bool StrikeTechnique(float damage, float range, bool forward = true) =>
            TargetInReach(range, forward) && DealDamage(damage);

        internal void StrikeTechniqueRay(Vector3 origin, Vector3 direction, float range, float damage)
        {
            if (opponent == null) return;
            var center = opponent.transform.TransformPoint(opponent.body.center);
            var along = Vector3.Dot(center - origin, direction);
            if (along <= 0 || along > range) return;
            var point = origin + direction * along;
            var miss = point - center;
            if (Mathf.Abs(miss.y) > opponent.body.height * .5f || Vector3.ProjectOnPlane(miss, Vector3.up).magnitude > opponent.body.radius + .14f)
                return;
            foreach (var hit in Physics.RaycastAll(origin, direction, along, Physics.AllLayers, QueryTriggerInteraction.Ignore))
                if (BlocksBody(hit.collider) && hit.collider != opponent.body) return;
            DealDamage(damage);
        }

        private void ApplyDamage(float damage, float range, bool behind = false)
        {
            if (TargetInReach(range, (motion != null || technique != null) && !behind)) DealDamage(damage);
        }

        private bool DealDamage(float damage)
        {
            if (damage <= 0) return false;
            if (IsSilver) damage *= 1.4f;
            technique?.EmpowerHit(ref damage);
            var result = opponent.ReceiveHit(damage, damage);
            if (result == HitResult.Blocked || result == HitResult.Hit || result == HitResult.Knockdown)
                technique?.IndraContact(opponent);
            if (result == HitResult.Hit || result == HitResult.Knockdown)
            {
                Combo.GainEnergy(chargePerHit);
                if (!IsInUltimate) Combo.GainGauge(chargePerHit);
                return true;
            }
            return false;
        }

        public void EndRecovery()
        {
            bool chain = Combat.State == CombatState.GroundCombo || Combat.State == CombatState.AirCombo;
            recovery = pendingDamage = 0;
            Combat.FinishAction();
            technique?.Cancel();
            if (motion != null) motion.ReturnToMovement();
            if (chain && motion != null && comboCanContinue && Combo.LightCount < 4) comboGrace = .34f;
            else Combo.ResetChain();
            comboCanContinue = false;
        }

        private bool HasAnimator => motion == null && animator != null && animator.runtimeAnimatorController != null;

        private void BeginRecovery(float seconds, ComboStrike strike = ComboStrike.None, float damage = 0, string clip = null)
        {
            recovery = seconds;
            technique?.Cancel();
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
            if (!trainingControls || !HasMikhailSkills)
                for (int i = 0; i < SkillCount; i++)
                    if (keyboard[(Key)((int)Key.Digit1 + i)].wasPressedThisFrame) TryTechnique(i);
            if (keyboard.rKey.wasPressedThisFrame) TryUltimate();
            if (keyboard.fKey.wasPressedThisFrame) TryRise();
        }

        private static float Axis(bool positive, bool negative) => (positive ? 1 : 0) - (negative ? 1 : 0);
    }
}
