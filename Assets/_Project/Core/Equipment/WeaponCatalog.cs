#nullable enable
using System;
using System.Collections.Generic;
using System.Linq;
using System.Numerics;

namespace VAT.Core.Equipment
{
    public enum WeaponCategory
    {
        Katana, Spear, Sword, DrillSpear, Rapier, Axe, Greatsword, Hammer, Cane, Odachi
    }

    public sealed class WeaponAxisContract
    {
        internal WeaponAxisContract() { }

        public Vector3 Pivot => Vector3.Zero;
        public Vector3 TipAxis => Vector3.UnitZ;
        public Vector3 EdgeAxis => Vector3.UnitY;
    }

    public sealed class WeaponCombatStats
    {
        internal WeaponCombatStats(string gearId, string moves, float rate, float range, float stop,
            int[] lightDamage, int heavyDamage, float postureMultiplier, float heavyEndSeconds,
            float? hitStopWeight, float? chargedAttackRate)
        {
            GearId = gearId;
            Moves = moves;
            Rate = rate;
            Range = range;
            Stop = stop;
            LightDamage = Array.AsReadOnly((int[])lightDamage.Clone());
            HeavyDamage = heavyDamage;
            PostureMultiplier = postureMultiplier;
            HeavyEndSeconds = heavyEndSeconds;
            HitStopWeight = hitStopWeight;
            ChargedAttackRate = chargedAttackRate;
        }

        public string GearId { get; }
        public string Moves { get; }
        public float Rate { get; }
        public float Range { get; }
        public float Stop { get; }
        public IReadOnlyList<int> LightDamage { get; }
        public int HeavyDamage { get; }
        public float PostureMultiplier { get; }
        public float HeavyHitSeconds => .4f;
        public float HeavyEndSeconds { get; }
        public float? HitStopWeight { get; }
        public float? ChargedAttackRate { get; }
    }

    public sealed class WeaponDefinition
    {
        private const string ModelDirectory = "Assets/_Project/Art/Models/Weapons/";
        private const string TextureDirectory = "Assets/_Project/Art/Textures/Weapons/";
        private static readonly WeaponAxisContract GripAxes = new WeaponAxisContract();

        internal WeaponDefinition(string id, string displayName, WeaponCategory category,
            string[] owners, WeaponCombatStats? combatStats = null, bool hasSheath = false)
        {
            Id = id;
            DisplayName = displayName;
            Category = category;
            Owners = Array.AsReadOnly((string[])owners.Clone());
            CombatStats = combatStats;
            var assetName = "Weapon_" + id;
            ModelAssetPath = ModelDirectory + assetName + ".fbx";
            SheathModelAssetPath = hasSheath ? ModelDirectory + assetName + "_Sheath.fbx" : null;
            TexturePrefix = TextureDirectory + assetName + "/";
        }

        public string Id { get; }
        public string DisplayName { get; }
        public WeaponCategory Category { get; }
        public IReadOnlyList<string> Owners { get; }
        public string ModelAssetPath { get; }
        public string? SheathModelAssetPath { get; }
        public string TexturePrefix { get; }
        public string AlbedoAssetPath => TexturePrefix + "Albedo.png";
        public string MetallicRoughnessAssetPath => TexturePrefix + "MetallicRoughness.png";
        public string NormalAssetPath => TexturePrefix + "Normal.png";
        public string EmissionAssetPath => TexturePrefix + "Emission.png";
        public string EquipSocket => WeaponCatalog.SocketWeaponRight;
        public string? SheathSocket => SheathModelAssetPath == null ? null : WeaponCatalog.SocketSheathHipLeft;
        public WeaponAxisContract PivotAxisContract => GripAxes;

        /// <summary>Base da arma em vatBattles, antes de atributos ou forja; null para armas sem GEAR.</summary>
        public WeaponCombatStats? CombatStats { get; }
    }

    public static class WeaponCatalog
    {
        public const string SocketWeaponRight = "Socket_Weapon_R";
        public const string SocketWeaponLeft = "Socket_Weapon_L";
        public const string SocketSheathHipLeft = "Socket_Sheath_Hip_L";
        public const string SocketSheathBack = "Socket_Sheath_Back";

        private static readonly string[] Shinkai = { "shinkai" };
        private static readonly string[] Mikhail = { "mikhail" };
        private static readonly string[] Thomas = { "thomas" };
        private static readonly string[] Trio = { "shinkai", "thomas", "mikhail" };

        // Base de src/combat/tuning.js (MOVES) com as alterações de src/combat/gear.js (ITEMS).
        public static IReadOnlyList<WeaponDefinition> All { get; } = Array.AsReadOnly(new[]
        {
            new WeaponDefinition("ShinkaiKatana", "Katana de Shinkai", WeaponCategory.Katana, Shinkai,
                Stats("katana", "katana", 1.14f, 3.1f, 1.75f, new[] { 15, 15, 18, 30 }, 56), hasSheath: true),
            new WeaponDefinition("MikhailKatana", "Katana de Mikhail", WeaponCategory.Katana, Mikhail, hasSheath: true),
            new WeaponDefinition("LancaRa", "Lança da Criação: Ra", WeaponCategory.Spear, Thomas,
                Stats("lancara", "lance", 1.02f, 3.8f, 2.3f, new[] { 17, 17, 21, 36 }, 66, weight: 1.15f)),
            new WeaponDefinition("LancaSerpente", "Lança da Criação: Serpente", WeaponCategory.Spear, Thomas,
                Stats("lancaserp", "lance", 1.02f, 3.8f, 2.3f, new[] { 17, 17, 21, 36 }, 66, weight: 1.15f)),
            new WeaponDefinition("Kazerehai", "Kazerehai", WeaponCategory.Katana, Mikhail, hasSheath: true),
            new WeaponDefinition("EspadaRubra", "Espada Rubra", WeaponCategory.Sword, Mikhail,
                Stats("rubra", "sword", 1.08f, 3.1f, 1.8f, new[] { 16, 16, 20, 33 }, 58, 1.1f)),
            new WeaponDefinition("PerfuradoraMontanhas", "Perfuradora de Montanhas", WeaponCategory.DrillSpear, Shinkai,
                Stats("drill", "drill", .92f, 4.1f, 2.3f, new[] { 20, 20, 24, 40 }, 78, 1.3f, .62f, 1.25f)),
            new WeaponDefinition("RetalhadoraNuvens", "Retalhadora de Nuvens", WeaponCategory.Katana, Mikhail,
                Stats("retalhadora", "katana", 1.14f, 3.45f, 1.9f, new[] { 14, 14, 17, 29 }, 56, .95f)),
            new WeaponDefinition("Starcutter", "Starcutter", WeaponCategory.Sword, Mikhail,
                Stats("starcutter", "katana", 1.26f, 3.1f, 1.75f, new[] { 13, 13, 16, 28 }, 56, .85f)),
            new WeaponDefinition("KatanaCacadora", "Katana Caçadora", WeaponCategory.Katana, Thomas,
                Stats("cacadora", "katana", 1.08f, 3.1f, 1.75f, new[] { 16, 16, 20, 33 }, 56, 1.1f)),
            new WeaponDefinition("Rapieira", "Rapieira", WeaponCategory.Rapier, Trio,
                Stats("rapier", "rapier", 1.2f, 3.5f, 2.05f, new[] { 13, 13, 16, 30 }, 54, .85f)),
            new WeaponDefinition("MachadinhaCombate", "Machadinha de Combate", WeaponCategory.Axe, Thomas,
                Stats("hatchet", "hatchet", 1f, 2.7f, 1.5f, new[] { 20, 20, 24, 38 }, 74, 1.35f, .62f, 1.35f)),
            new WeaponDefinition("EspadaSaqueadora", "Espada Saqueadora", WeaponCategory.Greatsword, Thomas,
                Stats("saqueadora", "maul", .74f, 3.5f, 2f, new[] { 25, 25, 31, 50 }, 108, 1.4f, .66f, 1.6f, .72f)),
            new WeaponDefinition("BengalaSnape", "Bengala do Snape", WeaponCategory.Cane, new[] { "snape" }),
            new WeaponDefinition("Aurora", "Aurora", WeaponCategory.Katana, new[] { "kaizerluz" },
                Stats("aurora", "katana", 1.14f, 3.1f, 1.75f, new[] { 15, 15, 18, 30 }, 56)),
            new WeaponDefinition("Marreta", "Marreta", WeaponCategory.Hammer, Mikhail,
                Stats("maul", "maul", .68f, 3.2f, 1.85f, new[] { 26, 26, 31, 51 }, 108, 1.5f, .66f, 1.6f, .64f)),
            new WeaponDefinition("EspadaOsso", "Espada de Osso", WeaponCategory.Sword, Trio,
                Stats("osso", "sword", 1f, 3.3f, 1.8f, new[] { 19, 19, 24, 38 }, 58, 1.2f)),
            new WeaponDefinition("LancaGeada", "Lança de Geada", WeaponCategory.Spear, Trio,
                Stats("geada", "rapier", 1.18f, 3.7f, 2.05f, new[] { 16, 16, 19, 33 }, 54, .9f)),
            new WeaponDefinition("MachadoChifre", "Machado de Chifre", WeaponCategory.Axe, Trio,
                Stats("chifre", "hatchet", 1f, 2.7f, 1.5f, new[] { 21, 21, 26, 42 }, 74, 1.55f, .62f, 1.35f)),
            new WeaponDefinition("NoiteSata", "Noite de Satã", WeaponCategory.Katana, Trio,
                Stats("noite", "katana", 1.16f, 3.3f, 1.75f, new[] { 17, 17, 21, 35 }, 56, 1.05f)),
            new WeaponDefinition("Mizurehai", "Mizurehai", WeaponCategory.Katana, new[] { "mizu" }),
            new WeaponDefinition("Denkirehai", "Denkirehai", WeaponCategory.Odachi, Shinkai)
        });

        private static readonly IReadOnlyDictionary<string, WeaponDefinition> Index =
            All.ToDictionary(weapon => weapon.Id, StringComparer.Ordinal);

        public static WeaponDefinition ById(string id) => Index[id];

        public static bool TryGet(string? id, out WeaponDefinition? weapon)
        {
            if (id != null && Index.TryGetValue(id, out var known))
            {
                weapon = known;
                return true;
            }

            weapon = null;
            return false;
        }

        public static IReadOnlyList<WeaponDefinition> ByCategory(WeaponCategory category) =>
            Array.AsReadOnly(All.Where(weapon => weapon.Category == category).ToArray());

        /// <summary>Lista todos os modelos compatíveis, não apenas os que preferem o encaixe.</summary>
        public static IReadOnlyList<WeaponDefinition> GetBySocket(string? socket)
        {
            switch (socket)
            {
                case SocketWeaponRight:
                case SocketWeaponLeft:
                    return All;
                case SocketSheathHipLeft:
                case SocketSheathBack:
                    return Array.AsReadOnly(All.Where(weapon => weapon.SheathModelAssetPath != null).ToArray());
                default:
                    return Array.Empty<WeaponDefinition>();
            }
        }

        private static WeaponCombatStats Stats(string gearId, string moves, float rate, float range, float stop,
            int[] lightDamage, int heavyDamage, float postureMultiplier = 1f, float heavyEndSeconds = .58f,
            float? weight = null, float? chargedRate = null) =>
            new WeaponCombatStats(gearId, moves, rate, range, stop, lightDamage, heavyDamage,
                postureMultiplier, heavyEndSeconds, weight, chargedRate);
    }
}
