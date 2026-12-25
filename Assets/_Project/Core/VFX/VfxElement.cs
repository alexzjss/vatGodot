using System;

namespace VAT.Core.VFX
{
    public enum VfxElement { None, Lightning, Fire, Wind, Water, Poison, Smoke, Dark, GoldAura }

    public readonly struct VfxColor
    {
        public VfxColor(float r, float g, float b) { R = r; G = g; B = b; }
        public float R { get; }
        public float G { get; }
        public float B { get; }
    }

    public readonly struct VfxPalette
    {
        public VfxPalette(VfxColor body, VfxColor core) { Body = body; Core = core; }
        public VfxColor Body { get; }
        public VfxColor Core { get; }
    }

    public static class VfxPresets
    {
        public static VfxPalette For(VfxElement element) => element switch
        {
            VfxElement.None => new VfxPalette(new VfxColor(.72f, .82f, .94f), new VfxColor(1.3f, 1.15f, 1.02f)),
            VfxElement.Lightning => new VfxPalette(new VfxColor(.18f, .55f, 2.5f), new VfxColor(2.5f, 3.2f, 4f)),
            VfxElement.Fire => new VfxPalette(new VfxColor(1.8f, .21f, .035f), new VfxColor(3.1f, 2.4f, 1.35f)),
            VfxElement.Wind => new VfxPalette(new VfxColor(.48f, .91f, .82f), new VfxColor(1.2f, 1.55f, 1.4f)),
            VfxElement.Water => new VfxPalette(new VfxColor(.08f, .46f, .86f), new VfxColor(1.35f, 2f, 2.2f)),
            VfxElement.Poison => new VfxPalette(new VfxColor(.28f, .51f, .11f), new VfxColor(.85f, 1.45f, .27f)),
            VfxElement.Smoke => new VfxPalette(new VfxColor(.38f, .39f, .43f), new VfxColor(.91f, .82f, .69f)),
            VfxElement.Dark => new VfxPalette(new VfxColor(.32f, .06f, .49f), new VfxColor(1.45f, .44f, 1.9f)),
            VfxElement.GoldAura => new VfxPalette(new VfxColor(1.8f, .71f, .08f), new VfxColor(3.1f, 2.45f, 1.25f)),
            _ => throw new ArgumentOutOfRangeException(nameof(element))
        };
    }

    internal static class VfxTime
    {
        public static double NonNegative(double value, string name)
        {
            if (value < 0 || double.IsNaN(value) || double.IsInfinity(value))
                throw new ArgumentOutOfRangeException(name);
            return value;
        }
    }
}
