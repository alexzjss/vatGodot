using System;
using System.Collections;
using UnityEngine;

namespace VAT.Runtime.Combat
{
    [RequireComponent(typeof(Animation), typeof(FighterController))]
    public sealed class MikhailMotion : MonoBehaviour
    {
        public static readonly string[] SkillNames = { "Passo_do_Cão_de_Caça", "Lâmina_de_Vento", "Wakaze",
            "Canhão_de_Aura", "Tornado_Cinético", "Forma_Prateada" };

        [SerializeField] private Animation player;
        [SerializeField] private Transform weaponSocket;
        [SerializeField] private TrailRenderer trail;
        [SerializeField] private Transform leftHand;
        [SerializeField] private Transform leftFoot;
        [SerializeField] private Transform rightFoot;
        private Vector3 previousTip;
        private bool hasPreviousTip;
        private LineRenderer silverAura;
        private LineRenderer silverGlow;
        private string current;
        private bool acting;
        private FighterController fighter;

        public void Configure(Animation animationPlayer, Transform socket, TrailRenderer bladeTrail)
        {
            player = animationPlayer;
            weaponSocket = socket;
            trail = bladeTrail;
        }

        private void Awake() => fighter = GetComponent<FighterController>();

        public float Act(string name)
        {
            var clip = player.GetClip(name);
            if (clip == null || clip.length <= 0) return 0;
            current = name;
            acting = true;
            if (trail != null)
            {
                trail.Clear();
                trail.emitting = name.StartsWith("Attack_", StringComparison.Ordinal) ||
                    name == SkillNames[0] || name == SkillNames[1] || name == SkillNames[2];
            }
            player[name].time = 0;
            player.CrossFade(name, .055f);
            return clip.length;
        }

        public void ReturnToMovement()
        {
            acting = false;
            if (trail != null) trail.emitting = false;
        }

        public void Move(float speed, bool airborne)
        {
            if (acting) return;
            string next = airborne ? "Jump" : speed > 4.2f ? "Run" : speed > .12f ? "Walk" : "Idle";
            if (current == next && player.IsPlaying(next)) return;
            current = next;
            player[next].time = 0;
            player.CrossFade(next, .11f);
        }

        public void OnMikhailImpact(string name)
        {
            if (!acting || current != name) return;
            fighter.ResolveMikhailImpact(name);
        }

        public void SetSkillBones(Transform palm, Transform footL, Transform footR)
        {
            leftHand = palm;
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
            previousTip = trail.transform.position;
            hasPreviousTip = true;
            if (trail.sharedMaterial != null) UpdateSilver();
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
            ReturnToMovement();
        }
    }
}
