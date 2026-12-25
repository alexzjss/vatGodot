using System;
using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Combat
{
    internal sealed class CombatProjectile : MonoBehaviour
    {
        private FighterController target;
        private Vector3 direction;
        private bool guided;
        private float remaining;
        private Action impact;
        private Material material;

        public static void Launch(FighterController source, FighterController victim, ElementType element, float range,
            bool guided, Action impact)
        {
            var root = new GameObject("Projétil elemental", typeof(CombatProjectile));
            root.transform.position = Chest(source);
            var projectile = root.GetComponent<CombatProjectile>();
            projectile.target = victim;
            projectile.remaining = range;
            projectile.direction = (Chest(victim) - root.transform.position).normalized;
            projectile.guided = guided;
            projectile.impact = impact;
            var shader = Shader.Find("Sprites/Default");
            if (shader == null) return;
            projectile.material = new Material(shader);
            var trail = root.AddComponent<TrailRenderer>();
            trail.sharedMaterial = projectile.material;
            trail.time = .16f;
            trail.minVertexDistance = .04f;
            trail.startWidth = .18f;
            trail.endWidth = 0;
            trail.startColor = ReactionImpact.ElementColor(element);
            trail.endColor = Color.clear;
        }

        private void Update()
        {
            if (target == null || !target.isActiveAndEnabled || !target.Combat.IsStanding)
            {
                Destroy(gameObject);
                return;
            }
            var origin = transform.position;
            var toTarget = Chest(target) - origin;
            if (guided)
                direction = Vector3.RotateTowards(direction, toTarget.normalized, Time.deltaTime * 8, 0);
            float step = Mathf.Min(remaining, Time.deltaTime * 25);
            var closest = direction * Mathf.Clamp(Vector3.Dot(toTarget, direction), 0, step);
            if ((closest - toTarget).sqrMagnitude <= .65f * .65f)
            {
                impact?.Invoke();
                Destroy(gameObject);
                return;
            }
            transform.position = origin + direction * step;
            remaining -= step;
            if (remaining <= 0) Destroy(gameObject);
        }

        private static Vector3 Chest(FighterController actor) => actor.transform.position + Vector3.up;

        private void OnDestroy() => Destroy(material);
    }
}
