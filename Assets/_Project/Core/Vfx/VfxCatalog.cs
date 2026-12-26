using System;
using System.Collections.Generic;

namespace VAT.Core.Vfx
{
    public enum VfxId
    {
        BasicSlash, HeavySlash, HitSparks, PerfectParry, BladeLock,
        Raijin, Indra, LightningCannon, Tsukuyomi, GoldenForm, DemonicForm,
        Fuhaku, Wakaze, Eakatta, Kumoze, CelestialWalk, IceShards, SilverLightArmor,
        Enbu, CreationSpear, HekirekiIssen, Exzeram, Disarmare, Clymutare, PoisonAura, HumanFurnace,
        SolarLight, FireLion, Amaterasu, Cataclysm
    }

    [Flags]
    public enum VfxLayer
    {
        Ribbon = 1, Lightning = 2, Beam = 4, Dome = 8, Aura = 16, Crystal = 32, Particles = 64, Smoke = 128
    }

    public sealed class VfxDefinition
    {
        internal VfxDefinition(VfxId id, string name, string owner, VfxLayer layers,
            VfxColor accent, VfxColor core, float emission, float smoke)
        {
            Id = id;
            Name = name;
            Owner = owner;
            Layers = layers;
            Accent = accent;
            Core = core;
            Emission = emission;
            Smoke = smoke;
        }

        public VfxId Id { get; }
        public string Name { get; }
        public string Owner { get; }
        public VfxLayer Layers { get; }
        public bool UsesScreenDistortion => false;
        internal VfxColor Accent { get; }
        internal VfxColor Core { get; }
        internal float Emission { get; }
        internal float Smoke { get; }
    }

    public static class VfxCatalog
    {
        private const string Combat = "combat", Shinkai = "shinkai", Mikhail = "mikhail", Thomas = "thomas";
        private const VfxLayer Ribbon = VfxLayer.Ribbon, Lightning = VfxLayer.Lightning, Beam = VfxLayer.Beam,
            Dome = VfxLayer.Dome, Aura = VfxLayer.Aura, Crystal = VfxLayer.Crystal,
            Particles = VfxLayer.Particles, Smoke = VfxLayer.Smoke;

        public static IReadOnlyList<VfxDefinition> All { get; } = Array.AsReadOnly(new[]
        {
            Effect(VfxId.BasicSlash, "Corte Básico", Combat, Ribbon, 0xADBFC9, 0xEAF3F8, 1.1f),
            Effect(VfxId.HeavySlash, "Corte Pesado/Especial", Combat, Ribbon | Particles, 0xCF7741, 0xFFE4BC, 2.2f),
            Effect(VfxId.HitSparks, "Impactos/Hit-Sparks", Combat, Particles, 0xFF8D38, 0xFFECD5, 2.5f),
            Effect(VfxId.PerfectParry, "Aparo Perfeito", Combat, Ribbon | Particles, 0xF9B951, 0xFFF4C9, 3.2f),
            Effect(VfxId.BladeLock, "Trava de Lâminas", Combat, Lightning | Particles, 0xEF7135, 0xFFDFAC, 2.7f),
            Effect(VfxId.Raijin, "Raijin", Shinkai, Lightning | Particles, 0xFFC03D, 0xFFE9AD, 3.4f),
            Effect(VfxId.Indra, "Indra", Shinkai, Lightning | Ribbon | Particles, 0xCFA531, 0xF9F4CE, 4.5f),
            Effect(VfxId.LightningCannon, "Canhão de Raios", Shinkai, Beam | Lightning | Particles, 0xFFBC43, 0xFFF7DD, 6f),
            Effect(VfxId.Tsukuyomi, "Domínio Tsukuyomi", Shinkai, Dome | Ribbon | Smoke | Particles, 0x2D2458, 0xBEAAEF, 2.4f, 0.75f),
            Effect(VfxId.GoldenForm, "Forma Dourada", Shinkai, Aura | Lightning | Particles, 0xE79F32, 0xFFF0B9, 4f),
            Effect(VfxId.DemonicForm, "Forma Demoníaca", Shinkai, Aura | Lightning | Smoke, 0x160F27, 0x97518D, 2.7f, 0.55f),
            Effect(VfxId.Fuhaku, "Fūhaku: Lâmina de Vendaval", Mikhail, Ribbon | Particles, 0x78C6CD, 0xE0F7F5, 2f),
            Effect(VfxId.Wakaze, "Wakaze", Mikhail, Ribbon | Aura | Particles, 0x69AFA0, 0xC9F0DA, 1.8f),
            Effect(VfxId.Eakatta, "Eakatta", Mikhail, Ribbon | Crystal | Particles, 0x659CDA, 0xDBF6FF, 3.1f),
            Effect(VfxId.Kumoze, "Kumoze: Marca da Nuvem", Mikhail, Dome | Ribbon | Smoke, 0xA9BEC9, 0xE0F6FF, 2.1f, 0.48f),
            Effect(VfxId.CelestialWalk, "Andar Celeste", Mikhail, Ribbon | Particles, 0x70B9CB, 0xD9F5FF, 1.8f),
            Effect(VfxId.IceShards, "Gelo: Estilhaços Prismáticos", Mikhail, Crystal | Particles, 0x68AFD9, 0xDCF8FF, 2.1f),
            Effect(VfxId.SilverLightArmor, "Armadura de Luz Prateada", Mikhail, Aura | Crystal | Particles, 0x9EAED2, 0xEAF6FF, 3.2f),
            Effect(VfxId.Enbu, "Enbu", Thomas, Ribbon | Aura | Particles, 0xE65C29, 0xFFDB91, 3.4f),
            Effect(VfxId.CreationSpear, "Lança da Criação", Thomas, Ribbon | Beam | Particles, 0xEB692B, 0xFFE0A4, 3.8f),
            Effect(VfxId.HekirekiIssen, "Hekireki Issen", Thomas, Lightning | Ribbon | Particles, 0xDEA344, 0xFFF0BE, 3.6f),
            Effect(VfxId.Exzeram, "Exzeram", Thomas, Beam | Particles, 0xE19C4C, 0xFFE7BA, 2.6f),
            Effect(VfxId.Disarmare, "Disarmare", Thomas, Ribbon | Particles, 0xBA4738, 0xFFD1A6, 2.4f),
            Effect(VfxId.Clymutare, "Clymutare", Thomas, Ribbon | Aura | Particles, 0x715FB3, 0xE8CEFF, 2.5f),
            Effect(VfxId.PoisonAura, "Veneno/Aura", Thomas, Aura | Smoke | Particles, 0x438A47, 0xACCC77, 1.5f, 0.85f),
            Effect(VfxId.HumanFurnace, "Fornalha Humana", Thomas, Aura | Smoke | Particles, 0xB33B1F, 0xFFC067, 3.8f, 0.6f),
            Effect(VfxId.SolarLight, "Luz Solar", "kaiser", Beam | Aura | Particles, 0xF5A332, 0xFFF2B0, 5f),
            Effect(VfxId.FireLion, "Leão de Fogo", "kaiser", Aura | Ribbon | Smoke | Particles, 0xDE5625, 0xFFD07A, 4.4f, 0.45f),
            Effect(VfxId.Amaterasu, "Amaterasu", "kaizer", Aura | Ribbon | Smoke | Particles, 0x291728, 0xD04848, 2.8f, 0.7f),
            Effect(VfxId.Cataclysm, "Cataclismo", "trio", Dome | Beam | Lightning | Ribbon | Smoke | Particles, 0xCB8D60, 0xFFF3D9, 7f, 0.4f)
        });

        private static readonly Dictionary<VfxId, VfxDefinition> ById = Index();

        public static bool TryGet(VfxId id, out VfxDefinition effect) => ById.TryGetValue(id, out effect);

        public static VfxDefinition Get(VfxId id)
        {
            if (!TryGet(id, out var effect)) throw new ArgumentOutOfRangeException(nameof(id));
            return effect;
        }

        private static Dictionary<VfxId, VfxDefinition> Index()
        {
            var index = new Dictionary<VfxId, VfxDefinition>(All.Count);
            foreach (var effect in All) index.Add(effect.Id, effect);
            return index;
        }

        private static VfxDefinition Effect(VfxId id, string name, string owner, VfxLayer layers,
            int accent, int core, float emission, float smoke = 0f)
            => new VfxDefinition(id, name, owner, layers, VfxColor.FromSrgb(accent), VfxColor.FromSrgb(core), emission, smoke);
    }
}
