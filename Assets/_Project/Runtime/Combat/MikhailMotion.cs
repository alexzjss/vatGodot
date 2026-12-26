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
        public static readonly string[] SkillNames = { "Passo_do_Cão_de_Caça", "Lâmina_de_Vento", "Wakaze",
            "Canhão_de_Aura", "Tornado_Cinético", "Forma_Prateada" };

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
        private Vector3 previousTip;
        private bool hasPreviousTip;
        private LineRenderer silverAura;
        private LineRenderer silverGlow;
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
            Play(name, .055f);
            acting = true;
            if (trail != null)
            {
                trail.Clear();
                trail.emitting = name.StartsWith("Attack_", StringComparison.Ordinal) ||
                    name == SkillNames[0] || name == SkillNames[1] || name == SkillNames[2];
            }
            return duration;
        }

        public void ReturnToMovement()
        {
            StopPreview();
            acting = false;
            if (trail != null) trail.emitting = false;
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

        public void SetRigBones(Transform palm, Transform forearm, Transform footL, Transform footR)
        {
            leftHand = palm;
            rightForearm = forearm;
            leftFoot = footL;
            rightFoot = footR;
        }

        public void ResetBladeTrail()
        {
            if (trail != null) trail.Clear();
            hasPreviousTip = false;
        }

        private void LateUpdate()
        {
            if (trail == null) return;
            if (rightForearm != null && (!hasSkills || Array.IndexOf(SkillNames, current) < 0))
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
                var ribbon = Ribbon(SkillNames[0], 2, .055f, .26f);
                ribbon.SetPosition(0, foot.position + Vector3.up * .025f);
                ribbon.SetPosition(1, foot.position - direction * 2 + Vector3.up * .09f);
            }
        }

        public void EmitWind(int skill, Vector3 direction, Vector3 target)
        {
            if (trail == null || trail.sharedMaterial == null) return;
            switch (skill)
            {
                case 0:
                    var slash = Ribbon(SkillNames[0], 2, .12f, .15f);
                    slash.SetPosition(0, weaponSocket.position);
                    slash.SetPosition(1, trail.transform.position);
                    break;
                case 1:
                    var tip = trail.transform.position;
                    var sweep = Vector3.ProjectOnPlane(tip - previousTip, Vector3.up);
                    if (hasPreviousTip) direction = (direction + .4f * sweep.normalized).normalized;
                    StartCoroutine(WindBlade(tip, direction));
                    break;
                case 3:
                    if (leftHand != null) StartCoroutine(Beam(direction));
                    break;
                case 4:
                    var hand = leftHand == null ? weaponSocket.position : leftHand.position;
                    float reach = Vector3.Dot(hand - transform.position, direction);
                    var center = hand + direction * Mathf.Max(1.4f, Mathf.Min(5.5f,
                        Vector3.Dot(target - transform.position, direction)) - reach);
                    center.y = transform.position.y;
                    for (int i = 0; i < 3; i++)
                        Spiral(Ribbon(SkillNames[4], 25, .09f, .38f), center, 2.5f, .17f, .93f, i * 2.0944f);
                    break;
            }
        }

        private IEnumerator WindBlade(Vector3 start, Vector3 direction)
        {
            const float duration = .38f;
            var ribbon = Ribbon(SkillNames[1], 17, .14f, duration);
            var right = Vector3.Cross(Vector3.up, direction);
            for (float elapsed = 0; elapsed < duration && ribbon != null; elapsed += Time.deltaTime)
            {
                for (int i = 0; i < ribbon.positionCount; i++)
                {
                    float arc = i / (float)(ribbon.positionCount - 1) * 2 - 1;
                    ribbon.SetPosition(i, start + direction * (elapsed * 16 - .6f * arc * arc)
                        + (right + Vector3.up * .48f) * arc);
                }
                yield return null;
            }
        }

        private IEnumerator Beam(Vector3 direction)
        {
            const float duration = .66f;
            var beam = Ribbon(SkillNames[3], 2, .46f, duration);
            beam.startWidth = .035f;
            var core = Ribbon(SkillNames[3], 2, .16f, duration);
            core.startWidth = .025f;
            for (float elapsed = 0; elapsed < duration && beam != null && core != null; elapsed += Time.deltaTime)
            {
                var muzzle = leftHand.position + direction * .08f;
                var end = muzzle + direction * 16;
                beam.SetPosition(0, muzzle);
                beam.SetPosition(1, end);
                core.SetPosition(0, muzzle);
                core.SetPosition(1, end);
                yield return null;
            }
        }

        private void UpdateSilver()
        {
            if (!fighter.IsSilver)
            {
                if (silverAura != null) silverAura.enabled = silverGlow.enabled = false;
                return;
            }
            if (silverAura == null)
            {
                silverAura = Ribbon(SkillNames[5], 25, .055f, 0);
                silverGlow = Ribbon(SkillNames[5], 2, .04f, 0);
            }
            silverAura.enabled = silverGlow.enabled = true;
            var center = leftFoot != null && rightFoot != null
                ? (leftFoot.position + rightFoot.position) * .5f : transform.position;
            Spiral(silverAura, center, .55f, .48f, .15f, Time.time * 4.2f);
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
