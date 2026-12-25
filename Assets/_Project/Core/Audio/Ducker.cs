using System;

namespace VAT.Core.Audio
{
    public enum DuckReason { Dialogue, Ultimate, Parry }

    /// <summary>Abaixa música, ambiente e efeitos comuns em diálogos, supremos e no aparo perfeito.</summary>
    public sealed class Ducker
    {
        private struct Profile
        {
            public float Music, Ambient, Sfx, Attack, Release;
        }

        private static readonly Profile[] Profiles =
        {
            new Profile { Music = 0.35f, Ambient = 0.6f, Sfx = 0.8f, Attack = 0.25f, Release = 0.8f },
            new Profile { Music = 0.3f, Ambient = 0.3f, Sfx = 0.6f, Attack = 0.08f, Release = 1.2f },
            new Profile { Music = 0.55f, Ambient = 0.7f, Sfx = 1f, Attack = 0.02f, Release = 0.4f }
        };

        // tempo restante de cada motivo; infinito enquanto seguro, zero quando solto
        private readonly float[] remaining = new float[3];
        private float attack = 0.25f;
        private float release = 0.8f;

        public float Music { get; private set; } = 1;
        public float Ambient { get; private set; } = 1;
        /// <summary>Só vale para cues marcados como duckable.</summary>
        public float Sfx { get; private set; } = 1;

        public void Hold(DuckReason reason) => remaining[(int)reason] = float.PositiveInfinity;

        public void Release(DuckReason reason) => remaining[(int)reason] = 0;

        public void Pulse(DuckReason reason, float seconds)
        {
            if (float.IsNaN(seconds) || seconds <= 0) throw new ArgumentOutOfRangeException(nameof(seconds));
            remaining[(int)reason] = Math.Max(remaining[(int)reason], seconds);
        }

        public void Tick(float seconds)
        {
            float music = 1, ambient = 1, sfx = 1, fastest = float.MaxValue;
            for (int i = 0; i < remaining.Length; i++)
            {
                if (remaining[i] <= 0) continue;
                var profile = Profiles[i];
                music = Math.Min(music, profile.Music);
                ambient = Math.Min(ambient, profile.Ambient);
                sfx = Math.Min(sfx, profile.Sfx);
                if (profile.Attack < fastest)
                {
                    fastest = profile.Attack;
                    attack = profile.Attack;
                }
                release = profile.Release;
                remaining[i] = Math.Max(0, remaining[i] - seconds);
            }

            Music = Approach(Music, music, seconds);
            Ambient = Approach(Ambient, ambient, seconds);
            Sfx = Approach(Sfx, sfx, seconds);
        }

        private float Approach(float value, float target, float seconds)
        {
            float step = seconds / (target < value ? attack : release);
            return value + Math.Max(-step, Math.Min(step, target - value));
        }
    }
}
