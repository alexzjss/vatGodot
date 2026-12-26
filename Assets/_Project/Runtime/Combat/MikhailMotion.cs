using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Animation;

namespace VAT.Runtime.Combat
{
    [RequireComponent(typeof(FighterController))]
    public sealed class MikhailMotion : MonoBehaviour
    {
        public const string Hound = "Passo_do_Cão_de_Caça", Blade = "Lâmina_de_Vento",
            Wakaze = "Wakaze", Cannon = "Canhão_de_Aura", Tornado = "Tornado_Cinético", Silver = "Forma_Prateada";
        public static readonly string[] SkillNames = { Hound, Blade, Cannon, Tornado, Silver };
        private const float CannonBeamDuration = .66f;

        [SerializeField] private Animation player;
        [SerializeField] private Animator animator;
        [SerializeField] private Transform visual;
        [SerializeField] private bool hasSkills;
        [SerializeField] private float walk = 1.8f, run = 4.8f, sprint = 7.3f;
        [SerializeField] private Transform weaponSocket;
        [SerializeField] private TrailRenderer trail;
        [SerializeField] private Transform leftHand;
        [SerializeField] private Transform rightForearm;
        [SerializeField] private Transform leftFoot;
        [SerializeField] private Transform rightFoot;
        [SerializeField] private Transform rightHand;
        [SerializeField] private Transform weaponCarry;
        [SerializeField] private float cannonImpact;
        private Vector3 previousTip;
        private bool hasPreviousTip;
        private LineRenderer silverAura;
        private LineRenderer silverAuraRight;
        private LineRenderer silverGlow;
        private LineRenderer[] wakazeOrb;
        private LineRenderer[] cannonOrb;
        private LineRenderer[] cannonSparks;
        private LineRenderer beamHalo;
        private LineRenderer beamCore;
        private bool carryingWeapon;
        private Vector3 weaponGripPosition;
        private Quaternion weaponGripRotation;
        private string current;
        private bool acting;
        private bool previewing;
        private bool wasAirborne;
        private float settleUntil;
        private FighterController fighter;
        private readonly Dictionary<string, float> durations = new();
        public bool HasSkills => hasSkills;
        public bool IsLanding => !acting && current == "Land" && Time.time < settleUntil;

        public void Configure(Animation animationPlayer, Animator controller, Transform modelPivot,
            Transform socket, TrailRenderer bladeTrail, bool useSkills, float walkSpeed, float runSpeed, float sprintSpeed)
        {
            player = animationPlayer;
            animator = controller;
            visual = modelPivot;
            weaponSocket = socket;
            trail = bladeTrail;
            hasSkills = useSkills;
            (walk, run, sprint) = (walkSpeed, runSpeed, sprintSpeed);
        }

        private void Awake()
        {
            fighter = GetComponent<FighterController>();
            if (player == null && animator != null)
                foreach (var clip in animator.runtimeAnimatorController.animationClips)
                    durations[clip.name] = clip.length;
        }

        public float Act(string name)
        {
            StopPreview();
            float duration = Duration(name);
            if (duration <= 0) return 0;
            ClearCannon();
            Play(name, .055f);
            acting = true;
            if (name == Cannon && weaponCarry != null)
            {
                carryingWeapon = true;
                weaponGripPosition = weaponSocket.localPosition;
                weaponGripRotation = weaponSocket.localRotation;
            }
            if (trail != null)
            {
                trail.Clear();
                trail.emitting = name.StartsWith("Attack_", StringComparison.Ordinal) || name == Blade;
            }
            return duration;
        }

        public void ReturnToMovement()
        {
            StopPreview();
            acting = false;
            if (trail != null) trail.emitting = false;
            ClearWakaze();
            ClearCannon();
        }

        internal void BeginProceduralTechnique()
        {
            ReturnToMovement();
            SetVisualDirection(Vector3.zero, true);
        }

        public float BeginJump()
        {
            float startup = Duration("Jump_Start");
            settleUntil = Time.time + startup;
            SetVisualDirection(Vector3.zero, true);
            Play("Jump_Start", .045f);
            return startup;
        }

        public void Move(Vector3 velocity, bool airborne, bool guarding, bool knockedDown)
        {
            if (previewing) return;
            bool landed = wasAirborne && !airborne;
            wasAirborne = airborne;
            if (acting || guarding || knockedDown || airborne || Time.time < settleUntil || landed)
                SetVisualDirection(Vector3.zero, acting);
            if (acting) return;
            if (knockedDown)
            {
                if (current != "Knockdown") Play("Knockdown", .055f);
                return;
            }
            if (guarding)
            {
                if (current != "Guard_Loop") Play("Guard_Loop", .075f);
                return;
            }
            if (airborne)
            {
                if (current != "Jump_Air") Play("Jump_Air", .065f);
                return;
            }
            if (landed)
            {
                Play("Land", .045f);
                settleUntil = Time.time + Duration("Land");
                return;
            }
            if (Time.time < settleUntil) return;

            float speed = velocity.magnitude;
            float gait = speed < .12f ? 0 : speed < (walk + run) / 2 ? walk : speed < (run + sprint) / 2 ? run : sprint;
            string next = gait == 0 ? "Idle" : gait == walk ? "Walk" : gait == run ? "Run" : "Sprint";
            SetVisualDirection(gait == 0 ? Vector3.zero : velocity);
            if (player != null)
            {
                if (Duration(next) <= 0) return;
                float phase = current is "Walk" or "Run" or "Sprint" ? player[current].normalizedTime % 1 : 0;
                if (current != next || !player.IsPlaying(next))
                {
                    Play(next, .09f);
                    player[next].normalizedTime = phase;
                }
                player[next].speed = gait == 0 ? 1 : speed / gait;
            }
            else if (animator != null)
            {
                animator.SetFloat("Speed", gait);
                animator.SetFloat("StrideRate", gait == 0 ? 1 : speed / gait);
                if (current is not ("Idle" or "Walk" or "Run" or "Sprint"))
                    animator.CrossFadeInFixedTime("Base Layer.Locomotion", .09f, 0, 0);
                current = next;
            }
        }

        private float Duration(string name) => player != null ? player.GetClip(name)?.length ?? 0 :
            durations.TryGetValue(name, out float duration) ? duration : 0;

        internal bool Preview(string name)
        {
            if (acting || Duration(name) <= 0) return false;
            previewing = true;
            SetVisualDirection(Vector3.zero, true);
            if (player == null && (name is "Idle" or "Walk" or "Run" or "Sprint"))
            {
                animator.SetFloat("Speed", name == "Walk" ? walk : name == "Run" ? run : name == "Sprint" ? sprint : 0);
                animator.SetFloat("StrideRate", 1);
                animator.Play("Base Layer.Locomotion", 0, 0);
                current = name;
            }
            else
            {
                if (player != null) player[name].speed = 1;
                Play(name, .04f);
            }
            return true;
        }

        internal void StopPreview()
        {
            if (!previewing) return;
            previewing = false;
            current = null;
        }

        private void Play(string name, float fade)
        {
            if (Duration(name) <= 0) return;
            current = name;
            if (player != null)
            {
                player[name].time = 0;
                player.CrossFade(name, fade);
            }
            else if (animator != null)
                animator.CrossFadeInFixedTime("Base Layer." + name, fade, 0, 0);
        }

        private void SetVisualDirection(Vector3 direction, bool snap = false)
        {
            if (visual == null) return;
            var facing = direction.sqrMagnitude > .001f
                ? Quaternion.Inverse(transform.rotation) * Quaternion.LookRotation(direction) : Quaternion.identity;
            visual.localRotation = snap ? facing :
                Quaternion.Slerp(visual.localRotation, facing, 1 - Mathf.Exp(-24 * Time.deltaTime));
        }

        public void OnMikhailImpact(string name)
        {
            if (!acting || current != name) return;
            fighter.ResolveMikhailImpact(name);
        }

        public void OnSkillStep(string name)
        {
            if (acting && current == name) fighter.MoveMikhailForSkill(name);
        }

        public void SetRigBones(Transform palm, Transform forearm, Transform footL, Transform footR)
        {
            leftHand = palm;
            rightForearm = forearm;
            leftFoot = footL;
            rightFoot = footR;
        }

        public void SetCannonRig(Transform palm, Transform carry, float impact)
        {
            rightHand = palm;
            weaponCarry = carry;
            cannonImpact = impact;
        }

        public void ResetBladeTrail()
        {
            if (trail != null) trail.Clear();
            hasPreviousTip = false;
        }

        private void LateUpdate()
        {
            if (acting && current == Cannon && rightHand != null)
                UpdateCannon(player[Cannon]);
            if (carryingWeapon)
                weaponSocket.SetPositionAndRotation(weaponCarry.position, weaponCarry.rotation);
            if (trail == null) return;
            if (acting && current == Wakaze && player[Wakaze].time < .31f && trail.sharedMaterial != null)
                ChargeWakaze(player[Wakaze].time / .31f);
            if (rightForearm != null && !carryingWeapon &&
                (!hasSkills || (current != Wakaze && Array.IndexOf(SkillNames, current) < 0)))
                KeepBladeAhead(weaponSocket, rightForearm);
            previousTip = trail.transform.position;
            hasPreviousTip = true;
            if (hasSkills && trail.sharedMaterial != null) UpdateSilver();
        }

        public static void KeepBladeAhead(Transform socket, Transform forearm)
        {
            var arm = (socket.position - forearm.position).normalized;
            float back = -Mathf.Sin(HumanoidJointLimits.GripBack * Mathf.Deg2Rad);
            float alignment = Vector3.Dot(socket.up, arm);
            if (alignment >= back) return;
            var across = Vector3.ProjectOnPlane(socket.up, arm).normalized;
            if (across.sqrMagnitude < .001f) across = Vector3.ProjectOnPlane(socket.forward, arm).normalized;
            var blade = across * Mathf.Sqrt(1 - back * back) + arm * back;
            socket.rotation = Quaternion.FromToRotation(socket.up, blade) * socket.rotation;
        }

        public void EmitTakeoff(Vector3 direction)
        {
            if (trail == null || trail.sharedMaterial == null) return;
            foreach (var foot in new[] { leftFoot, rightFoot })
            {
                if (foot == null) continue;
                var ribbon = Ribbon(Hound, 2, .055f, .26f);
                ribbon.SetPosition(0, foot.position);
                ribbon.SetPosition(1, foot.position - direction * 2 + Vector3.up * .09f);
            }
        }

        public void EmitWind(string skill, Vector3 direction, Vector3 target, float damage)
        {
            if (skill == Tornado)
            {
                var center = transform.position + direction * Mathf.Clamp(
                    Vector3.Dot(target - transform.position, direction), 1.8f, 5.5f);
                if (fighter.TryFindGround(center, out var ground))
                    StartCoroutine(SeedTornado(leftHand.position, ground, damage));
                return;
            }
            if (trail == null || trail.sharedMaterial == null) return;
            switch (skill)
            {
                case Hound:
                    var slash = Ribbon(Hound, 2, .12f, .15f);
                    slash.SetPosition(0, weaponSocket.position);
                    slash.SetPosition(1, trail.transform.position);
                    break;
                case Blade:
                    var tip = trail.transform.position;
                    var axis = (tip - weaponSocket.position).normalized;
                    var tangent = hasPreviousTip ? Vector3.ProjectOnPlane(tip - previousTip, axis).normalized : Vector3.zero;
                    if (tangent.sqrMagnitude < .01f) tangent = Vector3.Cross(Vector3.up, direction);
                    StartCoroutine(WindBlade(tip, direction, axis, tangent));
                    break;
                case Cannon:
                    ClearCannonCharge();
                    if (rightHand != null)
                    {
                        beamHalo = Ribbon(Cannon, 2, .46f, CannonBeamDuration);
                        beamCore = Ribbon(Cannon, 2, .16f, CannonBeamDuration);
                    }
                    break;
            }
        }

        private IEnumerator WindBlade(Vector3 start, Vector3 direction, Vector3 axis, Vector3 tangent)
        {
            const float duration = .38f;
            var ribbon = Ribbon(Blade, 17, .14f, duration);
            for (float elapsed = 0; elapsed < duration && ribbon != null; elapsed += Time.deltaTime)
            {
                for (int i = 0; i < ribbon.positionCount; i++)
                {
                    float arc = i / (float)(ribbon.positionCount - 1) * 2 - 1;
                    ribbon.SetPosition(i, start + direction * (elapsed * 16) + axis * (arc * .67f)
                        + tangent * (-.55f * arc * arc));
                }
                yield return null;
            }
        }

        private void UpdateCannon(AnimationState state)
        {
            var time = state.time;
            var open = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(cannonImpact - .14f, cannonImpact, time));
            var recoil = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(cannonImpact, cannonImpact + .16f, time));
            var weight = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0, .14f, time)) *
                (1 - Mathf.SmoothStep(0, 1, Mathf.InverseLerp(cannonImpact + CannonBeamDuration, state.length, time)));
            var shoulderCenter = (leftHand.parent.parent.parent.position + rightHand.parent.parent.parent.position) * .5f;
            var tucked = shoulderCenter - transform.right * .30f - transform.up * .30f + transform.forward * .24f;
            var extended = shoulderCenter - transform.up * .12f + transform.forward * (.54f - .10f * recoil);
            var center = Vector3.Lerp(tucked, extended, open);
            var spread = Vector3.Lerp(transform.up * .14f - transform.right * .055f, -transform.right * .14f, open);
            AimPalm(leftHand, center + spread, Vector3.Slerp(-spread.normalized, transform.forward, open),
                -transform.right - transform.up, weight);
            AimPalm(rightHand, center - spread, Vector3.Slerp(spread.normalized, transform.forward, open),
                transform.right - transform.up, weight);

            if (time >= cannonImpact || beamCore != null)
            {
                ClearCannonCharge();
                if (beamCore != null && beamHalo != null)
                {
                    var elapsed = Mathf.Max(0, time - cannonImpact);
                    var fade = 1 - Mathf.InverseLerp(.49f, CannonBeamDuration, elapsed);
                    beamHalo.startWidth = .12f * fade;
                    beamCore.startWidth = .055f * fade;
                    beamHalo.endWidth = (.46f + .05f * Mathf.Sin(elapsed * 46)) * fade;
                    beamCore.endWidth = .16f * fade;
                    var muzzle = (leftHand.position + rightHand.position) * .5f +
                        (leftHand.forward + rightHand.forward).normalized * .06f;
                    var end = muzzle + transform.forward * 16;
                    beamHalo.SetPosition(0, muzzle);
                    beamHalo.SetPosition(1, end);
                    beamCore.SetPosition(0, muzzle);
                    beamCore.SetPosition(1, end);
                }
                return;
            }
            if (trail == null || trail.sharedMaterial == null) return;
            cannonOrb ??= new[] { Ribbon(Cannon, 25, .043f, 0), Ribbon(Cannon, 25, .034f, 0),
                Ribbon(Cannon, 25, .034f, 0) };
            if (cannonSparks == null)
            {
                cannonSparks = new LineRenderer[6];
                for (int i = 0; i < cannonSparks.Length; i++) cannonSparks[i] = Ribbon(Cannon, 2, .024f, 0);
            }
            var charge = Mathf.Clamp01(time / cannonImpact);
            var focus = (leftHand.position + rightHand.position) * .5f;
            var radius = Mathf.Lerp(.022f, .137f, charge) * (1 + .12f * Mathf.Sin(time * 40));
            DrawOrb(cannonOrb, focus, radius);
            for (int i = 0; i < cannonSparks.Length; i++)
            {
                var phase = Mathf.Repeat(time * (1.7f + charge) + i / (float)cannonSparks.Length, 1);
                var angle = i * 2.39996f + time * 7;
                var heading = new Vector3(Mathf.Cos(angle), Mathf.Sin(angle * 1.4f), Mathf.Sin(angle)).normalized;
                var distance = Mathf.Lerp(.70f, radius, phase);
                cannonSparks[i].SetPosition(0, focus + heading * (distance + .12f));
                cannonSparks[i].SetPosition(1, focus + heading * distance);
            }
        }

        private static void AimPalm(Transform palm, Vector3 target, Vector3 normal, Vector3 pole, float weight)
        {
            var hand = palm.parent;
            var elbow = hand.parent;
            var shoulder = elbow.parent;
            var a = Vector3.Distance(shoulder.position, elbow.position);
            var b = Vector3.Distance(elbow.position, hand.position);
            var palmRotation = Quaternion.FromToRotation(palm.forward, normal) * hand.rotation;
            var wrist = target - palmRotation * (Quaternion.Inverse(hand.rotation) * (palm.position - hand.position));
            var direction = (wrist - shoulder.position).normalized;
            var reach = Mathf.Clamp(Vector3.Distance(wrist, shoulder.position), Mathf.Abs(a - b) + .001f, a + b - .001f);
            var axis = Vector3.ProjectOnPlane(pole, direction).normalized;
            var along = (a * a + reach * reach - b * b) / (2 * reach);
            var joint = shoulder.position + direction * along + axis * Mathf.Sqrt(Mathf.Max(0, a * a - along * along));
            var shoulderTurn = Quaternion.FromToRotation(elbow.position - shoulder.position, joint - shoulder.position);
            shoulder.rotation = Quaternion.Slerp(Quaternion.identity, shoulderTurn, weight) * shoulder.rotation;
            var elbowTurn = Quaternion.FromToRotation(hand.position - elbow.position,
                shoulder.position + direction * reach - elbow.position);
            elbow.rotation = Quaternion.Slerp(Quaternion.identity, elbowTurn, weight) * elbow.rotation;
            hand.rotation = Quaternion.Slerp(hand.rotation, palmRotation, weight);
        }

        private void ClearCannonCharge()
        {
            ClearLines(ref cannonOrb);
            ClearLines(ref cannonSparks);
        }

        private void ClearCannon()
        {
            ClearCannonCharge();
            if (beamHalo != null) Destroy(beamHalo.gameObject);
            if (beamCore != null) Destroy(beamCore.gameObject);
            beamHalo = beamCore = null;
            if (!carryingWeapon) return;
            weaponSocket.SetLocalPositionAndRotation(weaponGripPosition, weaponGripRotation);
            carryingWeapon = false;
        }

        private IEnumerator SeedTornado(Vector3 hand, Vector3 ground, float damage)
        {
            var withFx = trail != null && trail.sharedMaterial != null;
            var seed = withFx ? Ribbon(Tornado, 19, .065f, .2f) : null;
            for (float t = 0; t < .18f; t += Time.deltaTime)
            {
                if (seed != null) Spiral(seed, Vector3.Lerp(hand, ground, t / .18f), .16f, .08f, .08f, t * 24);
                yield return null;
            }
            if (withFx)
                for (int i = 0; i < 3; i++)
                    Spiral(Ribbon(Tornado, 25, .09f, .55f), ground, 2.5f, .17f, .93f, i * 2.0944f);
            fighter.ResolveTornado(ground, damage);
        }

        private void ChargeWakaze(float progress)
        {
            wakazeOrb ??= new[]
            {
                Ribbon(Wakaze, 25, .035f, 0), Ribbon(Wakaze, 25, .035f, 0), Ribbon(Wakaze, 25, .035f, 0)
            };
            DrawOrb(wakazeOrb, leftHand.position + leftHand.forward * .075f, Mathf.Lerp(.025f, .19f, progress));
        }

        private static void DrawOrb(LineRenderer[] lines, Vector3 center, float radius)
        {
            for (int ring = 0; ring < lines.Length; ring++)
                for (int i = 0; i < lines[ring].positionCount; i++)
                {
                    var angle = i * Mathf.PI * 2 / (lines[ring].positionCount - 1);
                    var plane = Quaternion.Euler(Time.time * 280 + ring * 60, ring * 60, Time.time * 210);
                    lines[ring].SetPosition(i, center + plane * new Vector3(Mathf.Cos(angle), Mathf.Sin(angle), 0) * radius);
                }
        }

        private void ClearWakaze() => ClearLines(ref wakazeOrb);

        private void ClearLines(ref LineRenderer[] lines)
        {
            if (lines == null) return;
            foreach (var line in lines)
            {
                line.enabled = false;
                Destroy(line.gameObject);
            }
            lines = null;
        }

        public void ReleaseWakaze()
        {
            ClearWakaze();
            if (trail == null || trail.sharedMaterial == null) return;
            StartCoroutine(LaunchWakaze(leftHand.position + leftHand.forward * .1f, transform.forward));
        }

        private IEnumerator LaunchWakaze(Vector3 start, Vector3 direction)
        {
            const float duration = .25f;
            var orb = new[] { Ribbon(Wakaze, 25, .065f, duration), Ribbon(Wakaze, 25, .045f, duration),
                Ribbon(Wakaze, 25, .045f, duration) };
            for (float t = 0; t < duration && orb[0] != null; t += Time.deltaTime)
            {
                DrawOrb(orb, start + direction * (.36f * Mathf.Clamp01(t / .085f)), Mathf.Lerp(.19f, .33f, t / duration));
                yield return null;
            }
        }

        private void UpdateSilver()
        {
            if (!fighter.IsSilver)
            {
                if (silverAura != null) silverAura.enabled = silverAuraRight.enabled = silverGlow.enabled = false;
                return;
            }
            if (silverAura == null)
            {
                silverAura = Ribbon(Silver, 25, .035f, 0);
                silverAuraRight = Ribbon(Silver, 25, .035f, 0);
                silverGlow = Ribbon(Silver, 2, .04f, 0);
            }
            silverAura.enabled = silverAuraRight.enabled = silverGlow.enabled = true;
            Spiral(silverAura, leftFoot.position, .16f, .13f, .03f, Time.time * 4.2f);
            Spiral(silverAuraRight, rightFoot.position, .16f, .13f, .03f, -Time.time * 4.2f);
            silverGlow.SetPosition(0, weaponSocket.position);
            silverGlow.SetPosition(1, trail.transform.position);
        }

        private static void Spiral(LineRenderer ribbon, Vector3 center, float height, float radius,
            float spread, float phase)
        {
            for (int i = 0; i < ribbon.positionCount; i++)
            {
                float t = i / (float)(ribbon.positionCount - 1);
                float angle = t * Mathf.PI * 4 + phase;
                float r = radius + t * spread;
                ribbon.SetPosition(i, center + new Vector3(Mathf.Sin(angle) * r, t * height, Mathf.Cos(angle) * r));
            }
        }

        private LineRenderer Ribbon(string label, int points, float width, float lifetime)
        {
            var effect = new GameObject(label).AddComponent<LineRenderer>();
            effect.transform.SetParent(transform, false);
            effect.sharedMaterial = trail.sharedMaterial;
            effect.positionCount = points;
            effect.startWidth = width * .55f;
            effect.endWidth = width;
            effect.startColor = new Color(.16f, .83f, .83f, .5f);
            effect.endColor = new Color(.73f, 1, .98f, .85f);
            if (lifetime > 0) Destroy(effect.gameObject, lifetime);
            return effect;
        }

        private void OnDisable()
        {
            current = null;
            hasPreviousTip = false;
            wasAirborne = false;
            settleUntil = 0;
            ReturnToMovement();
        }
    }
}
