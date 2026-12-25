using System;

namespace VAT.Core.Audio
{
    public enum MusicLayer { Exploration, Tension, Combat, Boss }

    public enum MusicState { Silence, Exploration, Tension, Combat, Boss }

    public struct MusicContext
    {
        public bool ThreatNearby;
        public bool InCombat;
        public bool BossFight;
        public bool Silenced;
    }

    /// <summary>
    /// Trilha em camadas sincronizadas: decide o estado e o volume de cada camada. A luta entra no próximo tempo do
    /// compasso; a volta à exploração espera um pouco e desce devagar, passando pela tensão.
    /// </summary>
    public sealed class MusicDirector
    {
        public const float CombatLingerSeconds = 5f;
        public const float BossLingerSeconds = 2f;
        public const float TensionLingerSeconds = 4f;
        public const float FadeInSeconds = 0.8f;
        public const float FadeOutSeconds = 3.5f;
        public const float SilenceFadeSeconds = 0.6f;

        // linhas: MusicState; colunas: MusicLayer
        private static readonly float[][] Mix =
        {
            new[] { 0f, 0f, 0f, 0f },
            new[] { 1f, 0f, 0f, 0f },
            new[] { 0.55f, 1f, 0f, 0f },
            new[] { 0f, 0.6f, 1f, 0f },
            new[] { 0f, 0.4f, 0.85f, 1f }
        };

        private readonly float beatSeconds;
        private readonly float[] levels = new float[4];
        private double clock;
        private double entryAt = -1;
        private float calmSeconds;

        public MusicDirector(int bpm = 96)
        {
            if (bpm <= 0) throw new ArgumentOutOfRangeException(nameof(bpm));
            beatSeconds = 60f / bpm;
            Reset(MusicState.Exploration);
        }

        public MusicState State { get; private set; }

        /// <summary>Volume da camada, com curva de potência constante para o crossfade não afundar no meio.</summary>
        public float Gain(MusicLayer layer) => (float)Math.Sin(levels[(int)layer] * Math.PI / 2);

        public void Reset(MusicState state)
        {
            State = state;
            clock = 0;
            entryAt = -1;
            calmSeconds = 0;
            Array.Copy(Mix[(int)state], levels, levels.Length);
        }

        public void Tick(float seconds, MusicContext context)
        {
            if (float.IsNaN(seconds) || float.IsInfinity(seconds) || seconds < 0)
                throw new ArgumentOutOfRangeException(nameof(seconds));
            clock += seconds;
            UpdateState(seconds, context);

            var target = Mix[(int)State];
            for (int i = 0; i < levels.Length; i++)
            {
                float fade = State == MusicState.Silence ? SilenceFadeSeconds :
                    target[i] > levels[i] ? FadeInSeconds : FadeOutSeconds;
                float step = seconds / fade;
                levels[i] += Math.Max(-step, Math.Min(step, target[i] - levels[i]));
            }
        }

        private static MusicState Desired(MusicContext context)
        {
            if (context.Silenced) return MusicState.Silence;
            if (context.InCombat) return context.BossFight ? MusicState.Boss : MusicState.Combat;
            return context.ThreatNearby ? MusicState.Tension : MusicState.Exploration;
        }

        private void UpdateState(float seconds, MusicContext context)
        {
            var desired = Desired(context);
            // sair do silêncio para uma luta também espera o tempo da música
            if (desired == MusicState.Silence || (State == MusicState.Silence && desired < MusicState.Combat))
            {
                State = desired;
                entryAt = -1;
                calmSeconds = 0;
                return;
            }

            if (desired > State)
            {
                calmSeconds = 0;
                if (desired < MusicState.Combat)
                {
                    State = desired;
                    return;
                }
                if (entryAt < 0) entryAt = Math.Ceiling((clock - seconds) / beatSeconds) * beatSeconds;
                if (clock + 1e-4 < entryAt) return;
                State = desired;
                entryAt = -1;
                return;
            }

            entryAt = -1;
            if (desired == State)
            {
                calmSeconds = 0;
                return;
            }

            calmSeconds += seconds;
            float linger = State == MusicState.Boss ? BossLingerSeconds :
                State == MusicState.Combat ? CombatLingerSeconds : TensionLingerSeconds;
            if (calmSeconds < linger) return;
            calmSeconds = 0;
            // fim de luta: respira na tensão antes de voltar à exploração
            State = State >= MusicState.Combat && desired < MusicState.Combat ? MusicState.Tension : desired;
        }
    }
}
