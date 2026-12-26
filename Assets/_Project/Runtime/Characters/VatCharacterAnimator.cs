using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Characters
{
    /// <summary>
    /// Toca os clipes do esqueleto mestre no Animator do modelo, por nome de estado. O controller é gerado
    /// por <b>VAT → Build Character Animator</b>.
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class VatCharacterAnimator : MonoBehaviour
    {
        public const string RateParameter = "Rate";
        public const string SpeedParameter = "Speed";

        [SerializeField] private Animator animator;
        [SerializeField, Min(0)] private float blendSeconds = .08f;

        private static readonly int RateHash = Animator.StringToHash(RateParameter);
        private static readonly int SpeedHash = Animator.StringToHash(SpeedParameter);
        private string current;

        public bool HasController => animator != null && animator.runtimeAnimatorController != null;

        public void Bind(Animator target)
        {
            animator = target;
            current = null;
        }

        /// <summary>Troca de clipe; o mesmo clipe só recomeça com <paramref name="restart"/>.</summary>
        public void Play(string clip, float rate = 1, bool restart = false, float offset = 0)
        {
            if (!HasController || !animator.isActiveAndEnabled) return;
            animator.SetFloat(RateHash, rate);
            if (current == clip && !restart) return;
            current = clip;
            animator.CrossFadeInFixedTime(clip, blendSeconds, 0, offset);
        }

        public void Locomote(float speed, float rate = 1)
        {
            if (!HasController || !animator.isActiveAndEnabled) return;
            animator.SetFloat(SpeedHash, speed);
            Play(CombatAnimationCatalog.Locomotion, rate);
        }

        // O Animator volta ao estado padrão quando o objeto é reativado.
        private void OnDisable() => current = null;
    }
}
