using UnityEngine;
using VAT.Runtime.VFX;

namespace VAT.Runtime.Data
{
    [CreateAssetMenu(menuName = "VAT/Skill")]
    public sealed class SkillDataSO : ScriptableObject
    {
        [SerializeField] private string skillId;
        [SerializeField] private string displayName;
        [SerializeField, Min(0)] private float energyCost = 25;
        [SerializeField, Min(0)] private float damage = 20;
        [SerializeField, Min(0.01f)] private float recoverySeconds = 0.45f;
        [SerializeField] private SkillVfxProfile vfxProfile;

        public string SkillId => skillId;
        public string DisplayName => displayName;
        public float EnergyCost => energyCost;
        public float Damage => damage;
        public float RecoverySeconds => recoverySeconds;
        public SkillVfxProfile VfxProfile => vfxProfile;
    }
}
