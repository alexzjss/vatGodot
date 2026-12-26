using System;
using System.Collections;
using UnityEngine;

namespace VAT.Runtime.Combat
{
    [RequireComponent(typeof(Animation), typeof(FighterController))]
    public sealed class MikhailMotion : MonoBehaviour
    {
        public const string Hound = "Passo_do_Cão_de_Caça", Blade = "Lâmina_de_Vento",
            Wakaze = "Wakaze", Cannon = "Canhão_de_Aura", Tornado = "Tornado_Cinético", Silver = "Forma_Prateada";
        public static readonly string[] SkillNames = { Hound, Blade, Cannon, Tornado, Silver };

        [SerializeField] private Animation player;
        [SerializeField] private Transform weaponSocket;
        [SerializeField] private TrailRenderer trail;
        [SerializeField] private Transform leftHand;
        [SerializeField] private Transform leftFoot;
        [SerializeField] private Transform rightFoot;
        private Vector3 previousTip;
        private bool hasPreviousTip;
        private LineRenderer silverAura;
        private LineRenderer silverAuraRight;
        private LineRenderer silverGlow;
        private LineRenderer[] wakazeOrb;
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
                trail.emitting = name.StartsWith("Attack_", StringComparison.Ordinal) || name == Blade;
            }
            player[name].time = 0;
            player.CrossFade(name, .055f);
            return clip.length;
        }

        public void ReturnToMovement()
        {
            acting = false;
            if (trail != null) trail.emitting = false;
            ClearWakaze();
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

        public void OnSkillStep(string name)
        {
            if (acting && current == name) fighter.MoveMikhailForSkill(name);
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
            if (acting && current == Wakaze && player[Wakaze].time < .31f && trail.sharedMaterial != null)
                ChargeWakaze(player[Wakaze].time / .31f);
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
                    if (leftHand != null) StartCoroutine(Beam(direction));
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

        private IEnumerator Beam(Vector3 direction)
        {
            const float duration = .66f;
            var beam = Ribbon(Cannon, 2, .46f, duration);
            beam.startWidth = .035f;
            var core = Ribbon(Cannon, 2, .16f, duration);
            core.startWidth = .025f;
            for (float elapsed = 0; elapsed < duration && beam != null && core != null; elapsed += Time.deltaTime)
            {
                var muzzle = leftHand.position + leftHand.forward * .025f;
                var end = muzzle + direction * 16;
                beam.SetPosition(0, muzzle);
                beam.SetPosition(1, end);
                core.SetPosition(0, muzzle);
                core.SetPosition(1, end);
                yield return null;
            }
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

        private void ClearWakaze()
        {
            if (wakazeOrb == null) return;
            foreach (var line in wakazeOrb)
            {
                line.enabled = false;
                Destroy(line.gameObject);
            }
            wakazeOrb = null;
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
            ReturnToMovement();
        }
    }
}
