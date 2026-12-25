using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Combat
{
    internal sealed class ReactionImpact : MonoBehaviour
    {
        private Material material;
        private LineRenderer[] sparks;
        private Color color;
        private float age;
        private float size;

        public static void Emit(Vector3 position, CombatFeedbackEvent feedback)
        {
            var shader = Shader.Find("Sprites/Default");
            if (shader == null) return;
            var root = new GameObject("Impacto elemental");
            root.transform.position = position;
            var effect = root.AddComponent<ReactionImpact>();
            effect.material = new Material(shader);
            effect.color = feedback.Reaction switch
            {
                ElementalReaction.Overload => new Color(1, .47f, .22f),
                ElementalReaction.Swirl => new Color(.55f, .85f, .78f),
                ElementalReaction.Eclipse => new Color(.77f, .61f, 1),
                _ => ElementColor(feedback.Element)
            };
            effect.size = feedback.ImpactIntensity;
            effect.sparks = new LineRenderer[feedback.Reaction == ElementalReaction.None ? 4 : 9];
            for (int i = 0; i < effect.sparks.Length; i++)
            {
                var stroke = new GameObject("Traço").AddComponent<LineRenderer>();
                stroke.transform.SetParent(root.transform, false);
                stroke.useWorldSpace = false;
                stroke.sharedMaterial = effect.material;
                stroke.positionCount = 3;
                stroke.widthMultiplier = .055f * effect.size;
                stroke.endWidth = .008f * effect.size;
                effect.sparks[i] = stroke;
            }
            effect.Paint(0);
        }

        internal static Color ElementColor(ElementType element) => element switch
        {
            ElementType.Fire => new Color(1, .52f, .26f),
            ElementType.Wind => new Color(.59f, .83f, .76f),
            ElementType.Shadow => new Color(.69f, .53f, .88f),
            _ => new Color(.68f, .80f, 1)
        };

        private void Update()
        {
            age += Time.unscaledDeltaTime;
            if (age >= .26f) Destroy(gameObject);
            else Paint(age / .26f);
        }

        private void Paint(float time)
        {
            for (int i = 0; i < sparks.Length; i++)
            {
                float angle = i * 2.4f;
                var direction = new Vector3(Mathf.Cos(angle), .35f + Mathf.Sin(i * 1.7f) * .65f, Mathf.Sin(angle));
                float length = size * (.35f + time) * (1 + .2f * Mathf.Cos(i * 4.2f));
                var inner = Color.Lerp(color, Color.white, .8f);
                inner.a = (1 - time) * .85f;
                var outer = color;
                outer.a = 0;
                var stroke = sparks[i];
                stroke.startColor = inner;
                stroke.endColor = outer;
                stroke.SetPosition(0, direction * length * .5f);
                stroke.SetPosition(1, (direction + Vector3.up * .18f) * length * .8f);
                stroke.SetPosition(2, direction * length);
            }
        }

        private void OnDestroy() => Destroy(material);
    }
}
