using System;
using UnityEngine;

namespace VAT.Runtime.Combat
{
    [RequireComponent(typeof(Animation), typeof(FighterController))]
    public sealed class MikhailMotion : MonoBehaviour
    {
        [Serializable]
        public struct Track
        {
            public string Name;
            public float Length;
        }

        public static readonly string[] SkillNames = { "Passo_do_Cão_de_Caça", "Lâmina_de_Vento", "Wakaze",
            "Canhão_de_Aura", "Tornado_Cinético", "Forma_Prateada" };

        [SerializeField] private Animation player;
        [SerializeField] private Transform weaponSocket;
        [SerializeField] private Track[] tracks;
        [SerializeField] private TrailRenderer trail;
        private string current;
        private bool acting;
        private FighterController fighter;

        public void Configure(Animation animationPlayer, Transform socket, Track[] clips, TrailRenderer bladeTrail)
        {
            player = animationPlayer;
            weaponSocket = socket;
            tracks = clips;
            trail = bladeTrail;
        }

        private void Awake() => fighter = GetComponent<FighterController>();

        public float Act(string name)
        {
            var track = Array.Find(tracks, entry => entry.Name == name);
            if (track.Length <= 0) return 0;
            current = name;
            acting = true;
            if (trail != null)
            {
                trail.Clear();
                trail.emitting = name.StartsWith("Attack_", StringComparison.Ordinal) ||
                    name == SkillNames[0] || name == SkillNames[1];
            }
            player[name].time = 0;
            player.CrossFade(name, .055f);
            return track.Length;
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
            var source = name == SkillNames[2] || name == SkillNames[3]
                ? Vector3.Lerp(weaponSocket.position, leftHand.position, name == SkillNames[3] ? .5f : 0)
                : weaponSocket.position;
            fighter.ResolveMikhailImpact(name, source);
        }

        [SerializeField] private Transform leftHand;
        public void SetLeftHand(Transform hand) => leftHand = hand;

        public void EmitWind(int skill, Vector3 origin, Vector3 direction, Vector3 target)
        {
            if (trail == null || trail.sharedMaterial == null) return;
            var right = Vector3.Cross(Vector3.up, direction);
            if (skill == 3)
            {
                var beam = Ribbon("Canhão de Aura", 2, .46f, .26f);
                beam.SetPosition(0, origin);
                beam.SetPosition(1, origin + direction * 16);
                return;
            }

            bool rising = skill == 4 || skill == 5;
            var center = skill == 4 ? Vector3.MoveTowards(transform.position, target, 5.5f)
                : skill == 5 ? transform.position : origin;
            for (int layer = 0; layer < (rising || skill == 2 ? 3 : 1); layer++)
            {
                const int segments = 24;
                var ribbon = Ribbon(SkillNames[skill], segments + 1, rising ? .09f : .14f,
                    skill == 5 ? 1.1f : .38f);
                for (int i = 0; i <= segments; i++)
                {
                    float t = i / (float)segments;
                    float angle = rising || skill == 2 ? t * Mathf.PI * (rising ? 4 : 2) + layer * 2.0944f
                        : (t - .5f) * 2.4f;
                    float radius = rising ? .28f + t * .80f : skill == 2 ? .34f : 1.1f;
                    var point = center + right * (Mathf.Sin(angle) * radius);
                    if (rising)
                        point += direction * (Mathf.Cos(angle) * radius) + Vector3.up * (t * 2.5f);
                    else
                        point += direction * (Mathf.Cos(angle) * radius) + Vector3.up * ((t - .5f) * .65f);
                    if (skill == 1) point += direction * 2.1f;
                    ribbon.SetPosition(i, point);
                }
            }
        }

        private LineRenderer Ribbon(string label, int points, float width, float lifetime)
        {
            var effect = new GameObject(label).AddComponent<LineRenderer>();
            effect.sharedMaterial = trail.sharedMaterial;
            effect.positionCount = points;
            effect.startWidth = width * .55f;
            effect.endWidth = width;
            effect.startColor = new Color(.16f, .83f, .83f, .5f);
            effect.endColor = new Color(.73f, 1, .98f, .85f);
            Destroy(effect.gameObject, lifetime);
            return effect;
        }

        private void OnDisable()
        {
            current = null;
            ReturnToMovement();
        }
    }
}
