using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Numerics;
using VAT.Core.Equipment;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class WeaponCatalogTests
    {
        [Fact]
        public void ContainsExactlyTheApprovedArsenal()
        {
            var approved = new[]
            {
                "ShinkaiKatana", "MikhailKatana", "LancaRa", "LancaSerpente", "Kazerehai",
                "EspadaRubra", "PerfuradoraMontanhas", "RetalhadoraNuvens", "Starcutter", "KatanaCacadora",
                "Rapieira", "MachadinhaCombate", "EspadaSaqueadora", "BengalaSnape", "Aurora", "Marreta",
                "EspadaOsso", "LancaGeada", "MachadoChifre", "NoiteSata", "Mizurehai", "Denkirehai"
            };
            var ids = WeaponCatalog.All.Select(weapon => weapon.Id).ToArray();

            Assert.Equal(22, WeaponCatalog.All.Count);
            Assert.Equal(22, ids.Distinct(StringComparer.Ordinal).Count());
            Assert.Equal(approved.OrderBy(id => id, StringComparer.Ordinal),
                ids.OrderBy(id => id, StringComparer.Ordinal));
            Assert.All(WeaponCatalog.All, weapon =>
            {
                Assert.False(string.IsNullOrWhiteSpace(weapon.DisplayName));
                Assert.NotEmpty(weapon.Owners);
                Assert.All(weapon.Owners, owner => Assert.False(string.IsNullOrWhiteSpace(owner)));
            });
        }

        [Fact]
        public void ResolvesEachAssetAgainstTheRepository()
        {
            var root = FindRepositoryRoot();
            Assert.All(WeaponCatalog.All, weapon =>
            {
                Assert.Equal("Assets/_Project/Art/Models/Weapons/Weapon_" + weapon.Id + ".fbx",
                    weapon.ModelAssetPath);
                AssertAssetExists(root, weapon.ModelAssetPath);
                if (weapon.SheathModelAssetPath != null)
                {
                    Assert.Equal("Assets/_Project/Art/Models/Weapons/Weapon_" + weapon.Id + "_Sheath.fbx",
                        weapon.SheathModelAssetPath);
                    AssertAssetExists(root, weapon.SheathModelAssetPath);
                }

                Assert.Equal("Assets/_Project/Art/Textures/Weapons/Weapon_" + weapon.Id + "/", weapon.TexturePrefix);
                var textures = new[]
                {
                    weapon.AlbedoAssetPath, weapon.MetallicRoughnessAssetPath,
                    weapon.NormalAssetPath, weapon.EmissionAssetPath
                };
                Assert.Equal(new[] { "Albedo.png", "MetallicRoughness.png", "Normal.png", "Emission.png" }
                    .Select(file => weapon.TexturePrefix + file), textures);
                Assert.All(textures, path => AssertAssetExists(root, path));
            });
        }

        [Fact]
        public void UsesTheMasterSkeletonSocketsAndGripAxes()
        {
            Assert.All(WeaponCatalog.All, weapon =>
            {
                Assert.Equal("Socket_Weapon_R", weapon.EquipSocket);
                Assert.Equal(Vector3.Zero, weapon.PivotAxisContract.Pivot);
                Assert.Equal(Vector3.UnitZ, weapon.PivotAxisContract.TipAxis);
                Assert.Equal(Vector3.UnitY, weapon.PivotAxisContract.EdgeAxis);
                Assert.Equal(weapon.SheathModelAssetPath == null ? null : "Socket_Sheath_Hip_L", weapon.SheathSocket);
            });
            Assert.Equal(WeaponCatalog.All, WeaponCatalog.GetBySocket("Socket_Weapon_R"));
            Assert.Equal(WeaponCatalog.All, WeaponCatalog.GetBySocket("Socket_Weapon_L"));

            var sheathed = new[] { "ShinkaiKatana", "MikhailKatana", "Kazerehai" };
            Assert.Equal(sheathed, WeaponCatalog.GetBySocket("Socket_Sheath_Hip_L").Select(weapon => weapon.Id));
            Assert.Equal(sheathed, WeaponCatalog.GetBySocket("Socket_Sheath_Back").Select(weapon => weapon.Id));
            Assert.Empty(WeaponCatalog.GetBySocket("Socket_Chest"));
            Assert.Empty(WeaponCatalog.GetBySocket(null));
        }

        [Fact]
        public void LooksUpKnownIdsAndRejectsUnknownIds()
        {
            Assert.All(WeaponCatalog.All, expected =>
            {
                Assert.True(WeaponCatalog.TryGet(expected.Id, out var actual));
                Assert.Same(expected, actual);
                Assert.Same(expected, WeaponCatalog.ById(expected.Id));
            });

            foreach (var invalid in new[] { null, "", "shinkaikatana", "Unknown" })
            {
                Assert.False(WeaponCatalog.TryGet(invalid, out var missing));
                Assert.Null(missing);
            }
            Assert.Throws<KeyNotFoundException>(() => WeaponCatalog.ById("Unknown"));
            Assert.Throws<ArgumentNullException>(() => WeaponCatalog.ById(null));
        }

        [Fact]
        public void FiltersByModelCategoryRatherThanCombatStyle()
        {
            Assert.Equal(new[] { "LancaRa", "LancaSerpente", "LancaGeada" },
                WeaponCatalog.ByCategory(WeaponCategory.Spear).Select(weapon => weapon.Id));
            Assert.Equal("Rapieira", Assert.Single(WeaponCatalog.ByCategory(WeaponCategory.Rapier)).Id);
            Assert.Equal("Denkirehai", Assert.Single(WeaponCatalog.ByCategory(WeaponCategory.Odachi)).Id);
            Assert.Empty(WeaponCatalog.ByCategory((WeaponCategory)(-1)));
        }

        [Fact]
        public void KeepsNarrativeWeaponsUntunedAndAppliesKnownGearOverrides()
        {
            var narrative = new[] { "MikhailKatana", "Kazerehai", "BengalaSnape", "Mizurehai", "Denkirehai" };
            Assert.Equal(narrative, WeaponCatalog.All.Where(weapon => weapon.CombatStats == null)
                .Select(weapon => weapon.Id));
            var rubra = WeaponCatalog.ById("EspadaRubra").CombatStats;
            Assert.NotNull(rubra);
            Assert.Equal("rubra", rubra.GearId);
            Assert.Equal(new[] { 16, 16, 20, 33 }, rubra.LightDamage);
            Assert.Equal(1.1f, rubra.PostureMultiplier);

            var drill = WeaponCatalog.ById("PerfuradoraMontanhas").CombatStats;
            Assert.NotNull(drill);
            Assert.Equal(4.1f, drill.Range);
            Assert.Equal(.62f, drill.HeavyEndSeconds);
            Assert.Equal(1.25f, drill.HitStopWeight);

            var greatsword = WeaponCatalog.ById("EspadaSaqueadora").CombatStats;
            Assert.NotNull(greatsword);
            Assert.Equal("maul", greatsword.Moves);
            Assert.Equal(2f, greatsword.Stop);
            Assert.Equal(108, greatsword.HeavyDamage);
            Assert.Equal(.72f, greatsword.ChargedAttackRate);
            Assert.Equal(new[] { "thomas" }, WeaponCatalog.ById("LancaRa").Owners);
            Assert.Equal(new[] { "shinkai", "thomas", "mikhail" }, WeaponCatalog.ById("Rapieira").Owners);
        }

        [Fact]
        public void DoesNotExposeMutableCatalogData()
        {
            var list = Assert.IsAssignableFrom<IList<WeaponDefinition>>(WeaponCatalog.All);
            var weapon = WeaponCatalog.ById("ShinkaiKatana");
            var owners = Assert.IsAssignableFrom<IList<string>>(weapon.Owners);
            var damage = Assert.IsAssignableFrom<IList<int>>(weapon.CombatStats.LightDamage);

            Assert.True(list.IsReadOnly);
            Assert.True(owners.IsReadOnly);
            Assert.True(damage.IsReadOnly);
            Assert.Throws<NotSupportedException>(() => { list[0] = WeaponCatalog.ById("MikhailKatana"); });
            Assert.Throws<NotSupportedException>(() => { owners[0] = "mikhail"; });
            Assert.Throws<NotSupportedException>(() => { damage[0] = 0; });
        }

        private static string FindRepositoryRoot()
        {
            for (var directory = new DirectoryInfo(AppContext.BaseDirectory); directory != null;
                directory = directory.Parent)
            {
                if (Directory.Exists(Path.Combine(directory.FullName, "ProjectSettings")) &&
                    File.Exists(Path.Combine(directory.FullName, "Tests", "VAT.Core.Tests", "VAT.Core.Tests.csproj")))
                    return directory.FullName;
            }

            throw new DirectoryNotFoundException("Could not locate the Unity project root from the test assembly.");
        }

        private static void AssertAssetExists(string root, string path)
        {
            var asset = new FileInfo(Path.Combine(root, path));
            Assert.True(asset.Exists && asset.Length > 0, "Missing or empty asset: " + path);
        }
    }
}
