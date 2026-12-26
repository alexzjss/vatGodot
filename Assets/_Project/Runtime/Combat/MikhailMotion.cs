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
        private AnimationState heldImpact;
        private float releaseImpactAt;
        private LineRenderer[] cannonOrb;
        private LineRenderer[] cannonSparks;
        private LineRenderer[] beamCoils;
        private LineRenderer[] beamRings;
        private LineRenderer beamHalo;
        private LineRenderer beamCore;
        private Light cinematicSun;
        private float sunIntensity;
        private readonly List<(GameObject Object, Mesh Mesh)> afterimages = new();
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
            RestoreArenaLight();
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
            if (name is Cannon or Wakaze)
            {
                cinematicSun = RenderSettings.sun;
                if (cinematicSun != null) sunIntensity = cinematicSun.intensity;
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
            ReleaseImpactPose();
            RestoreArenaLight();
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
            if (heldImpact != null && Time.unscaledTime >= releaseImpactAt) ReleaseImpactPose();
            if (cinematicSun != null && acting)
            {
                var state = player[current];
                var fadeIn = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0, current == Cannon ? .45f : .25f, state.time));
                var fadeOut = 1 - Mathf.SmoothStep(0, 1, Mathf.InverseLerp(state.length * .56f, state.length, state.time));
                cinematicSun.intensity = sunIntensity * (1 - .65f * fadeIn * fadeOut);
            }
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
            LeaveAfterimage();
            foreach (var foot in new[] { leftFoot, rightFoot })
            {
                if (foot == null) continue;
                var ribbon = Ribbon(Hound, 2, .055f, .26f);
                ribbon.SetPosition(0, foot.position);
                ribbon.SetPosition(1, foot.position - direction * 2 + Vector3.up * .09f);
                StartCoroutine(Sparks(Hound, foot.position, -direction * 3.5f, 8, .28f, .62f));
            }
        }

        internal void EmitWakazeRush(Vector3 direction)
        {
            if (trail == null || trail.sharedMaterial == null) return;
            LeaveAfterimage();
            StartCoroutine(Sparks(Wakaze, leftHand.position, -direction * 4, 12, .23f, .6f));
            foreach (var foot in new[] { leftFoot, rightFoot })
                StartCoroutine(Sparks(Wakaze, foot.position, -direction * 3, 7, .25f, .5f));
        }

        private void LeaveAfterimage()
        {
            if (visual == null) return;
            var ghosts = new List<(GameObject Object, Mesh Mesh)>();
            foreach (var source in visual.GetComponentsInChildren<SkinnedMeshRenderer>())
            {
                if (!source.enabled || source.sharedMesh == null) continue;
                var mesh = new Mesh();
                source.BakeMesh(mesh);
                var image = new GameObject("Silhueta de vento");
                image.transform.SetPositionAndRotation(source.transform.position, source.transform.rotation);
                image.transform.localScale = source.transform.lossyScale;
                image.AddComponent<MeshFilter>().sharedMesh = mesh;
                var renderer = image.AddComponent<MeshRenderer>();
                var materials = new Material[mesh.subMeshCount];
                for (int i = 0; i < materials.Length; i++) materials[i] = trail.sharedMaterial;
                renderer.sharedMaterials = materials;
                renderer.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                var ghost = (image, mesh);
                ghosts.Add(ghost);
                afterimages.Add(ghost);
            }
            if (ghosts.Count > 0) StartCoroutine(FadeAfterimages(ghosts));
        }

        private IEnumerator FadeAfterimages(List<(GameObject Object, Mesh Mesh)> ghosts)
        {
            const float life = .18f;
            var paint = new MaterialPropertyBlock();
            for (float t = 0; t < life; t += Time.deltaTime)
            {
                foreach (var ghost in ghosts)
                {
                    if (ghost.Object == null) continue;
                    paint.SetColor("_BaseColor", new Color(.18f, .62f, .71f, .28f * (1 - t / life)));
                    ghost.Object.GetComponent<MeshRenderer>().SetPropertyBlock(paint);
                }
                yield return null;
            }
            foreach (var ghost in ghosts)
            {
                afterimages.Remove(ghost);
                Destroy(ghost.Object);
                Destroy(ghost.Mesh);
            }
        }

        private void RestoreArenaLight()
        {
            if (cinematicSun != null) cinematicSun.intensity = sunIntensity;
            cinematicSun = null;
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
                    trail.emitting = true;
                    var slash = Ribbon(Hound, 2, .12f, .15f);
                    slash.SetPosition(0, weaponSocket.position);
                    slash.SetPosition(1, trail.transform.position);
                    StartCoroutine(Sparks(Hound, trail.transform.position, direction * 3, 14, .23f, 1));
                    break;
                case Blade:
                    var tip = trail.transform.position;
                    var axis = (tip - weaponSocket.position).normalized;
                    var tangent = hasPreviousTip ? Vector3.ProjectOnPlane(tip - previousTip, axis).normalized : Vector3.zero;
                    if (tangent.sqrMagnitude < .01f) tangent = Vector3.Cross(Vector3.up, direction);
                    StartCoroutine(WindBlade(tip, direction, axis, tangent));
                    StartCoroutine(Sparks(Blade, tip, direction * 5, 12, .31f, .92f));
                    if (fighter.TryFindGround(tip, out var floor))
                        StartCoroutine(Sparks(Blade, floor + Vector3.up * .05f, direction * 8, 12, .36f, .5f));
                    break;
                case Cannon:
                    ClearCannonCharge();
                    if (rightHand != null)
                    {
                        beamHalo = Ribbon(Cannon, 2, .46f, CannonBeamDuration);
                        beamCore = Ribbon(Cannon, 2, .16f, CannonBeamDuration);
                        beamCore.startColor = new Color(1, 1, 1, .95f);
                        beamCore.endColor = new Color(.85f, 1, 1, .9f);
                        beamCoils = new[] { Ribbon(Cannon, 97, .04f, 0), Ribbon(Cannon, 97, .066f, 0) };
                        beamRings = new LineRenderer[5];
                        for (int i = 0; i < beamRings.Length; i++) beamRings[i] = Ribbon(Cannon, 41, .065f, 0);
                        foreach (var foot in new[] { leftFoot, rightFoot })
                            StartCoroutine(Sparks(Cannon, foot.position, -direction * 3, 9, .41f, .55f));
                    }
                    break;
                case Silver:
                    foreach (var foot in new[] { leftFoot, rightFoot })
                    {
                        var origin = foot.position - Vector3.up * .025f;
                        StartCoroutine(ShockRings(Silver, origin, Vector3.right, Vector3.forward, 1.8f, .45f, 3));
                        StartCoroutine(Sparks(Silver, origin, Vector3.up * 3.4f, 14, .46f, .9f));
                    }
                    break;
            }
        }

        private IEnumerator WindBlade(Vector3 start, Vector3 direction, Vector3 axis, Vector3 tangent)
        {
            const float duration = .38f;
            var ribbon = Ribbon(Blade, 17, .14f, duration);
            var core = Ribbon(Blade, 17, .04f, duration);
            var echo = Ribbon(Blade, 17, .068f, duration);
            core.startColor = new Color(.83f, 1, 1, 1);
            for (float elapsed = 0; elapsed < duration && ribbon != null; elapsed += Time.deltaTime)
            {
                for (int i = 0; i < ribbon.positionCount; i++)
                {
                    float arc = i / (float)(ribbon.positionCount - 1) * 2 - 1;
                    var point = start + direction * (elapsed * 16) + axis * (arc * .67f)
                        + tangent * (-.55f * arc * arc);
                    ribbon.SetPosition(i, point);
                    core.SetPosition(i, point);
                    echo.SetPosition(i, point - (direction * .31f + tangent * .17f) * Mathf.Clamp01(elapsed * 18));
                }
                ribbon.widthMultiplier = core.widthMultiplier = echo.widthMultiplier = 1 - elapsed / duration;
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
                    for (int coil = 0; coil < beamCoils.Length; coil++)
                        for (int i = 0; i < beamCoils[coil].positionCount; i++)
                        {
                            float along = i / (float)(beamCoils[coil].positionCount - 1);
                            float angle = along * 52 + elapsed * (coil == 0 ? 26 : -19) + coil * Mathf.PI;
                            float spread = Mathf.Lerp(.02f, .50f, Mathf.Sqrt(along)) * fade;
                            beamCoils[coil].SetPosition(i, Vector3.Lerp(muzzle, end, along) +
                                spread * (transform.right * Mathf.Cos(angle) + Vector3.up * Mathf.Sin(angle)));
                            beamCoils[coil].enabled = fade > .001f;
                        }
                    for (int ring = 0; ring < beamRings.Length; ring++)
                    {
                        float distance = elapsed * 31 - ring * 3.2f;
                        var wave = beamRings[ring];
                        wave.enabled = distance > 0 && distance < 16 && fade > .001f;
                        if (!wave.enabled) continue;
                        wave.widthMultiplier = fade * (1 - distance / 16);
                        Circle(wave, muzzle + transform.forward * distance, transform.right, Vector3.up, .25f + distance * .048f);
                    }
                }
                return;
            }
            if (trail == null || trail.sharedMaterial == null) return;
            cannonOrb ??= new[] { Ribbon(Cannon, 25, .043f, 0), Ribbon(Cannon, 25, .034f, 0),
                Ribbon(Cannon, 25, .034f, 0) };
            if (cannonSparks == null)
            {
                cannonSparks = new LineRenderer[16];
                for (int i = 0; i < cannonSparks.Length; i++) cannonSparks[i] = Ribbon(Cannon, 2, .024f, 0);
                if (fighter.TryFindGround(transform.position, out var floor))
                    StartCoroutine(ShockRings(Cannon, floor + Vector3.up * .03f, Vector3.right, Vector3.forward, 2.2f, cannonImpact, 3));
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
            ClearLines(ref beamCoils);
            ClearLines(ref beamRings);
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
            {
                StartCoroutine(TornadoColumn(ground));
                StartCoroutine(ShockRings(Tornado, ground + Vector3.up * .025f, Vector3.right, Vector3.forward, 1.65f, .44f, 2));
            }
            fighter.ResolveTornado(ground, damage);
        }

        private IEnumerator TornadoColumn(Vector3 ground)
        {
            const float life = .64f;
            var rings = new[] { Ribbon(Tornado, 65, .15f, life), Ribbon(Tornado, 57, .085f, life), Ribbon(Tornado, 43, .05f, life) };
            var debris = new LineRenderer[20];
            for (int i = 0; i < debris.Length; i++) debris[i] = Ribbon(Tornado, 2, .04f, life);
            for (float t = 0; t < life && rings[0] != null; t += Time.deltaTime)
            {
                float fade = Mathf.Sin(Mathf.PI * Mathf.Clamp01(t / life));
                for (int i = 0; i < rings.Length; i++)
                {
                    float spin = i == 1 ? -1 : 1;
                    Spiral(rings[i], ground, 2.65f * Mathf.Sqrt(fade), .23f + i * .12f, .65f - i * .10f,
                        spin * (t * 24 + i * 2.1f), spin);
                    rings[i].widthMultiplier = fade;
                }
                for (int i = 0; i < debris.Length; i++)
                {
                    float rise = Mathf.Repeat(t * (1.5f + i * .032f) + i * .137f, 1);
                    float angle = i * 2.4f + t * 19;
                    var radial = new Vector3(Mathf.Cos(angle), 0, Mathf.Sin(angle));
                    var point = ground + radial * (.25f + rise * .8f) + Vector3.up * (rise * 2.6f * fade);
                    debris[i].SetPosition(0, point);
                    debris[i].SetPosition(1, point + radial * .09f + Vector3.up * .12f);
                    debris[i].widthMultiplier = fade;
                }
                yield return null;
            }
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
            heldImpact = player[Wakaze];
            heldImpact.speed = 0;
            releaseImpactAt = Time.unscaledTime + .055f;
            if (trail == null || trail.sharedMaterial == null) return;
            var center = leftHand.position + leftHand.forward * .1f;
            StartCoroutine(LaunchWakaze(center, transform.forward));
            StartCoroutine(ShockRings(Wakaze, center, transform.right, Vector3.up, 1.3f, .4f, 3));
            StartCoroutine(ShockRings(Wakaze, center, transform.forward, Vector3.up, 1.6f, .43f, 2));
            StartCoroutine(Sparks(Wakaze, center, transform.forward * 2.4f, 25, .43f, 1.6f));
            StartCoroutine(WindDome(center));
            if (fighter.TryFindGround(center, out var floor))
                StartCoroutine(ShockRings(Wakaze, floor + Vector3.up * .025f, Vector3.right, Vector3.forward, 2.65f, .46f, 3));
        }

        private void ReleaseImpactPose()
        {
            if (heldImpact != null) heldImpact.speed = 1;
            heldImpact = null;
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

        private IEnumerator WindDome(Vector3 center)
        {
            const float life = .32f;
            var layers = new[] { Ribbon(Wakaze, 65, .15f, life), Ribbon(Wakaze, 65, .083f, life), Ribbon(Wakaze, 65, .052f, life) };
            for (float t = 0; t < life && layers[0] != null; t += Time.deltaTime)
            {
                float phase = t / life;
                float reach = Mathf.Lerp(.17f, 1.85f, 1 - (1 - phase) * (1 - phase));
                for (int i = 0; i < layers.Length; i++)
                {
                    float yaw = i * Mathf.PI / layers.Length + t * 4;
                    var axis = new Vector3(Mathf.Cos(yaw), 0, Mathf.Sin(yaw));
                    Circle(layers[i], center, axis, Vector3.up * .8f, reach * (1 - i * .087f), Mathf.PI);
                    layers[i].widthMultiplier = 1 - phase;
                }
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
            float spread, float phase, float spin = 1)
        {
            for (int i = 0; i < ribbon.positionCount; i++)
            {
                float t = i / (float)(ribbon.positionCount - 1);
                float angle = spin * t * Mathf.PI * 4 + phase;
                float r = radius + t * spread;
                ribbon.SetPosition(i, center + new Vector3(Mathf.Sin(angle) * r, t * height, Mathf.Cos(angle) * r));
            }
        }

        private IEnumerator ShockRings(string label, Vector3 center, Vector3 x, Vector3 y, float range, float life, int count)
        {
            var rings = new LineRenderer[count];
            for (int i = 0; i < count; i++) rings[i] = Ribbon(label, 49, .095f - i * .014f, life);
            for (float t = 0; t < life && rings[0] != null; t += Time.deltaTime)
            {
                for (int ring = 0; ring < count; ring++)
                {
                    var phase = Mathf.Clamp01((t / life - ring * .12f) / (1 - ring * .12f));
                    float radius = Mathf.Lerp(.08f, range, 1 - (1 - phase) * (1 - phase));
                    rings[ring].widthMultiplier = phase > 0 ? 1 - phase : 0;
                    Circle(rings[ring], center, x, y, radius);
                }
                yield return null;
            }
        }

        private static void Circle(LineRenderer ring, Vector3 center, Vector3 x, Vector3 y, float radius, float arc = 2 * Mathf.PI)
        {
            for (int i = 0; i < ring.positionCount; i++)
            {
                float angle = arc * i / (ring.positionCount - 1);
                ring.SetPosition(i, center + radius * (x * Mathf.Cos(angle) + y * Mathf.Sin(angle)));
            }
        }

        private IEnumerator Sparks(string label, Vector3 center, Vector3 drift, int count, float life, float spread)
        {
            var sparks = new LineRenderer[count];
            for (int i = 0; i < count; i++) sparks[i] = Ribbon(label, 2, .034f, life);
            for (float t = 0; t < life && sparks[0] != null; t += Time.deltaTime)
            {
                float phase = t / life;
                for (int i = 0; i < count; i++)
                {
                    float angle = i * 2.399963f;
                    var force = drift + spread * new Vector3(Mathf.Cos(angle) * 3, 1 + .95f * Mathf.Sin(angle * 2), Mathf.Sin(angle) * 3);
                    var point = center + force * t - Vector3.up * (t * t * 2.5f);
                    sparks[i].SetPosition(0, point);
                    sparks[i].SetPosition(1, point - force * (.016f + (i % 5) * .003f));
                    sparks[i].widthMultiplier = 1 - phase;
                }
                yield return null;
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
            foreach (var ghost in afterimages)
            {
                Destroy(ghost.Object);
                Destroy(ghost.Mesh);
            }
            afterimages.Clear();
            current = null;
            hasPreviousTip = false;
            wasAirborne = false;
            settleUntil = 0;
            ReturnToMovement();
        }
    }
}
