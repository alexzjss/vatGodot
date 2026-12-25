using System;
using System.Numerics;

namespace VAT.Core.VFX
{
    public enum TrailStyle { Light, HeavyPainted, SpecialPainted }

    public readonly struct SlashTrailSample
    {
        internal SlashTrailSample(Vector3 root, Vector3 tip, double time)
        { Root = root; Tip = tip; Time = time; }

        public Vector3 Root { get; }
        public Vector3 Tip { get; }
        internal double Time { get; }
    }

    public sealed class SlashTrailBuffer
    {
        private readonly SlashTrailSample[] samples;
        private int first;
        private double time;

        public SlashTrailBuffer(int capacity = 32)
        {
            if (capacity < 2) throw new ArgumentOutOfRangeException(nameof(capacity));
            samples = new SlashTrailSample[capacity];
        }

        public int Count { get; private set; }
        public TrailStyle Style { get; private set; }
        public double Lifetime { get; private set; } = .12;
        public float Width { get; private set; } = .17f;

        public SlashTrailSample this[int index] => (uint)index < (uint)Count
            ? samples[(first + index) % samples.Length]
            : throw new ArgumentOutOfRangeException(nameof(index));

        public void SetStyle(TrailStyle style)
        {
            switch (style)
            {
                case TrailStyle.Light: Lifetime = .12; Width = .17f; break;
                case TrailStyle.HeavyPainted: Lifetime = .25; Width = .85f; break;
                case TrailStyle.SpecialPainted: Lifetime = .32; Width = 1; break;
                default: throw new ArgumentOutOfRangeException(nameof(style));
            }
            Style = style;
            Clear();
        }

        public void AddSample(Vector3 root, Vector3 tip)
        {
            if (Count == samples.Length) RemoveFirst();
            samples[(first + Count) % samples.Length] = new SlashTrailSample(root, tip, time);
            Count++;
        }

        public void Tick(double deltaSeconds)
        {
            VfxTime.NonNegative(deltaSeconds, nameof(deltaSeconds));
            time += deltaSeconds;
            while (Count > 0 && time - samples[first].Time >= Lifetime - 1e-9) RemoveFirst();
            if (Count == 0) time = 0;
        }

        public float GetNormalizedAge(int index) => (float)Math.Min(1, (time - this[index].Time) / Lifetime);

        public void Clear()
        {
            first = 0;
            Count = 0;
            time = 0;
        }

        private void RemoveFirst()
        {
            first = (first + 1) % samples.Length;
            Count--;
        }
    }
}
