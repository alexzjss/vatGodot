using System;

namespace VAT.Core.Vfx
{
    public enum VfxTonePreset { SemiRealistic, VibrantAnime }

    public readonly struct VfxToneSettings
    {
        private VfxToneSettings(float saturation, float emission, float contrast, float smoke)
        {
            Saturation = saturation;
            Emission = emission;
            Contrast = contrast;
            Smoke = smoke;
        }

        public float Saturation { get; }
        public float Emission { get; }
        public float Contrast { get; }
        public float Smoke { get; }

        public static VfxToneSettings For(VfxTonePreset preset)
        {
            switch (preset)
            {
                case VfxTonePreset.SemiRealistic: return new VfxToneSettings(0.82f, 0.78f, 0.88f, 1.15f);
                case VfxTonePreset.VibrantAnime: return new VfxToneSettings(1.18f, 1.35f, 1.18f, 0.72f);
                default: throw new ArgumentOutOfRangeException(nameof(preset));
            }
        }
    }

    public readonly struct VfxColor
    {
        public VfxColor(float red, float green, float blue)
        {
            R = red;
            G = green;
            B = blue;
        }

        public float R { get; }
        public float G { get; }
        public float B { get; }

        internal static VfxColor FromSrgb(int hex) => new VfxColor(
            ToLinear((hex >> 16) & 255), ToLinear((hex >> 8) & 255), ToLinear(hex & 255));

        private static float ToLinear(int channel)
        {
            float value = channel / 255f;
            return value <= 0.04045f ? value / 12.92f : MathF.Pow((value + 0.055f) / 1.055f, 2.4f);
        }
    }

    public readonly struct VfxPalette
    {
        internal VfxPalette(VfxColor accent, VfxColor core, float smokeOpacity)
        {
            Accent = accent;
            Core = core;
            SmokeOpacity = smokeOpacity;
        }

        public VfxColor Accent { get; }
        public VfxColor Core { get; }
        public float SmokeOpacity { get; }
    }

    public static class VfxColorPalette
    {
        public static VfxPalette Resolve(VfxId id, VfxTonePreset preset)
        {
            var effect = VfxCatalog.Get(id);
            var settings = VfxToneSettings.For(preset);
            return new VfxPalette(Grade(effect.Accent, settings, 1f),
                Grade(effect.Core, settings, effect.Emission * settings.Emission),
                Math.Min(1f, effect.Smoke * settings.Smoke));
        }

        private static VfxColor Grade(VfxColor color, VfxToneSettings settings, float emission)
        {
            float luma = 0.2126f * color.R + 0.7152f * color.G + 0.0722f * color.B;
            float grade = MathF.Pow(luma, 1f / settings.Contrast) / luma;
            return new VfxColor(
                Channel(color.R, luma, settings.Saturation) * grade * emission,
                Channel(color.G, luma, settings.Saturation) * grade * emission,
                Channel(color.B, luma, settings.Saturation) * grade * emission);
        }

        private static float Channel(float value, float luma, float saturation)
            => Math.Max(0f, luma + (value - luma) * saturation);
    }
}
