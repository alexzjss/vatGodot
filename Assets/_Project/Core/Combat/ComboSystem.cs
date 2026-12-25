using System;

namespace VAT.Core.Combat
{
    public enum ComboInput { Light, Heavy }
    public enum ComboStrike { None, Light, Heavy, GuardBreak, Launcher, Knockback, Finisher, AirLight, AirSlam, AirChase }

    public sealed class ComboSystem
    {
        private const int MaxLights = 4;
        private int lightCount;
        private bool airChain;
        private bool launchPending;
        private bool chainEnded;
        private bool hasStrike;

        public ComboSystem(float maxEnergy = 100, float maxGauge = 100)
        {
            DifficultyTuning.CheckAmount(maxEnergy, nameof(maxEnergy), true);
            DifficultyTuning.CheckAmount(maxGauge, nameof(maxGauge), true);
            MaxEnergy = maxEnergy;
            MaxGauge = maxGauge;
        }

        public float MaxEnergy { get; }
        public float MaxGauge { get; }
        public float Energy { get; private set; }
        public float Gauge { get; private set; }
        public int LightCount => lightCount;
        public int HitCount { get; private set; }
        public float ComboDamageMultiplier => Math.Max(0.45f, 1f - 0.10f * Math.Max(0, HitCount - 1));
        public bool IsAirborne => airChain || launchPending;
        public bool IsLaunchPending => launchPending;
        public bool CanDashCancel => hasStrike || launchPending;
        public bool CanUseUltimate => Gauge >= MaxGauge;

        public ComboStrike Attack(ComboInput input, bool airborne = false)
        {
            if (input != ComboInput.Light && input != ComboInput.Heavy)
                throw new ArgumentOutOfRangeException(nameof(input));

            bool useAir = airborne || launchPending || airChain;
            if (launchPending) TryAirChase();
            if (useAir != airChain)
            {
                ResetChain();
                airChain = useAir;
            }

            if (chainEnded) return ComboStrike.None;
            if (input == ComboInput.Light)
            {
                if (lightCount == MaxLights) return ComboStrike.None;
                CountStrike();
                lightCount++;
                if (airChain && lightCount == MaxLights)
                {
                    chainEnded = true;
                    return ComboStrike.AirSlam;
                }
                return airChain ? ComboStrike.AirLight : ComboStrike.Light;
            }

            CountStrike();
            chainEnded = true;
            if (airChain) return ComboStrike.AirSlam;
            switch (lightCount)
            {
                case 1: return ComboStrike.GuardBreak;
                case 2:
                    launchPending = true;
                    return ComboStrike.Launcher;
                case 3: return ComboStrike.Knockback;
                case 4: return ComboStrike.Finisher;
                default: return ComboStrike.Heavy;
            }
        }

        public bool TryDashCancel()
        {
            if (launchPending) return TryAirChase();
            if (!hasStrike) return false;
            ResetChain();
            return true;
        }

        public bool TryAirChase()
        {
            if (!launchPending) return false;
            lightCount = 0;
            airChain = true;
            launchPending = chainEnded = hasStrike = false;
            return true;
        }

        private void CountStrike()
        {
            HitCount++;
            hasStrike = true;
        }

        public void Land()
        {
            if (airChain && chainEnded) ResetChain();
        }

        public void ResetChain()
        {
            lightCount = 0;
            HitCount = 0;
            airChain = launchPending = chainEnded = hasStrike = false;
        }

        public void GainEnergy(float amount)
        {
            DifficultyTuning.CheckAmount(amount, nameof(amount));
            Energy = Math.Min(MaxEnergy, Energy + amount);
        }

        public bool TrySpendEnergy(float amount)
        {
            if (!TryDrainEnergy(amount)) return false;
            ResetChain();
            return true;
        }

        internal bool TryDrainEnergy(float amount)
        {
            DifficultyTuning.CheckAmount(amount, nameof(amount));
            if (Energy < amount) return false;
            Energy -= amount;
            return true;
        }

        public void GainGauge(float amount)
        {
            DifficultyTuning.CheckAmount(amount, nameof(amount));
            Gauge = Math.Min(MaxGauge, Gauge + amount);
        }

        public bool TryUltimate()
        {
            if (!CanUseUltimate) return false;
            Gauge = 0;
            ResetChain();
            return true;
        }
    }
}
