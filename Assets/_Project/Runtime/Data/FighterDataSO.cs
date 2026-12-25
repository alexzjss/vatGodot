using UnityEngine;

namespace VAT.Runtime.Data
{
    [CreateAssetMenu(menuName = "VAT/Fighter")]
    public sealed class FighterDataSO : ScriptableObject
    {
        [SerializeField] private string fighterId;
        [SerializeField] private string displayName;
        [SerializeField, Min(1)] private float maxHealth = 100;
        [SerializeField, Min(0)] private float maxGuard = 30;
        [SerializeField, Min(0)] private int extraFlaskCharges;
        [SerializeField] private GameObject stagePrefab;
        [SerializeField] private SkillDataSO[] skills;

        public string FighterId => fighterId;
        public string DisplayName => displayName;
        public float MaxHealth => maxHealth;
        public float MaxGuard => maxGuard;
        public int ExtraFlaskCharges => extraFlaskCharges;
        public GameObject StagePrefab => stagePrefab;
        public SkillDataSO[] Skills => skills;
    }
}
