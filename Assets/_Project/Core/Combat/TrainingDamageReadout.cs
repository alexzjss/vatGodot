namespace VAT.Core.Combat
{
    public sealed class TrainingDamageReadout
    {
        private float? previousHealth;

        public float LastDamage { get; private set; }

        public void Observe(float health)
        {
            DifficultyTuning.CheckAmount(health, nameof(health));
            if (previousHealth.HasValue && health < previousHealth.Value)
                LastDamage = previousHealth.Value - health;
            previousHealth = health;
        }

        public void Reset()
        {
            previousHealth = null;
            LastDamage = 0;
        }
    }
}
