using System;
using System.Collections.Generic;

namespace VAT.Core.Audio
{
    public struct SfxPlay
    {
        public int Voice;
        public string File;
        public float Volume;
        public float Pitch;
    }

    /// <summary>
    /// Escolhe a voz de cada efeito: limite por cue, intervalo mínimo, roubo da voz menos importante e uma gravação
    /// diferente da anterior, com pequena variação de altura e volume.
    /// </summary>
    public sealed class SfxVoiceAllocator
    {
        private struct Voice
        {
            public SfxCue Cue;
            public double Start, End;
        }

        private readonly Voice[] voices;
        private readonly Random random;
        private readonly Dictionary<string, double> lastStart = new Dictionary<string, double>(StringComparer.Ordinal);
        private readonly Dictionary<string, int> lastTake = new Dictionary<string, int>(StringComparer.Ordinal);

        public SfxVoiceAllocator(int voiceCount = 32, Random random = null)
        {
            if (voiceCount < 1) throw new ArgumentOutOfRangeException(nameof(voiceCount));
            voices = new Voice[voiceCount];
            this.random = random ?? new Random();
        }

        /// <param name="duration">Duração da gravação escolhida, em segundos, antes da variação de altura.</param>
        public bool TryPlay(SfxCue cue, double now, Func<string, float> duration, out SfxPlay play)
        {
            if (cue == null) throw new ArgumentNullException(nameof(cue));
            if (duration == null) throw new ArgumentNullException(nameof(duration));
            play = default(SfxPlay);
            double last;
            if (lastStart.TryGetValue(cue.Id, out last) && now - last < cue.Cooldown) return false;

            int slot = ChooseSlot(cue, now);
            if (slot < 0) return false;

            int take = NextTake(cue);
            float pitch = Lerp(cue.PitchMin, cue.PitchMax);
            string file = cue.Files[take];
            voices[slot] = new Voice
            {
                Cue = cue,
                Start = now,
                End = cue.Loop ? double.PositiveInfinity : now + Math.Max(0, duration(file)) / pitch
            };
            lastStart[cue.Id] = now;
            play = new SfxPlay
            {
                Voice = slot,
                File = file,
                Pitch = pitch,
                Volume = cue.Volume * Lerp(1 - cue.VolumeJitter, 1)
            };
            return true;
        }

        public void Free(int voice) => voices[voice] = default(Voice);

        private int ChooseSlot(SfxCue cue, double now)
        {
            int free = -1, same = 0, oldestSame = -1, victim = -1;
            for (int i = 0; i < voices.Length; i++)
            {
                if (voices[i].Cue == null || voices[i].End <= now)
                {
                    if (free < 0) free = i;
                    continue;
                }
                if (voices[i].Cue.Id == cue.Id)
                {
                    same++;
                    if (oldestSame < 0 || voices[i].Start < voices[oldestSame].Start) oldestSame = i;
                }
                if (victim < 0 || voices[i].Cue.Priority < voices[victim].Cue.Priority ||
                    (voices[i].Cue.Priority == voices[victim].Cue.Priority && voices[i].Start < voices[victim].Start))
                    victim = i;
            }

            if (same >= cue.MaxVoices) return oldestSame;
            if (free >= 0) return free;
            return voices[victim].Cue.Priority <= cue.Priority ? victim : -1;
        }

        private int NextTake(SfxCue cue)
        {
            int count = cue.Files.Count, previous;
            int take;
            if (count > 1 && lastTake.TryGetValue(cue.Id, out previous))
                take = (previous + 1 + random.Next(count - 1)) % count;
            else take = random.Next(count);
            lastTake[cue.Id] = take;
            return take;
        }

        private float Lerp(float from, float to) => from + (to - from) * (float)random.NextDouble();
    }
}
