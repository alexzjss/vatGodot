using System;
using System.IO;
using System.Linq;
using VAT.Core.Combat;
using VAT.Core.Story;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class SkillCatalogTests
    {
        private readonly SkillCatalog catalog = SkillCatalog.CreateDefault();

        [Fact]
        public void CatalogMatchesEveryRequiredSeedEntry()
        {
            var seeds = LoreSeedLoader.LoadTrioKitFile(Path.Combine(AppContext.BaseDirectory, "Seed", "trio_kit.json"));
            Assert.Equal(new[] { "shinkai", "thomas", "mikhail", "kaiser" }, catalog.Kits.Select(kit => kit.Id));
            Assert.Null(catalog.FindKit("kaizer"));
            Assert.Null(catalog.FindKit(null));

            foreach (var kit in catalog.Kits)
            {
                var seed = seeds.Single(item => item.Id == kit.Id);
                Assert.Equal(seed.Skills.Select(item => item.Name), kit.Skills.Select(item => item.Name));
                Assert.Equal(seed.Ultimates.Select(item => item.Name), kit.Ultimates.Select(item => item.Name));
                Assert.Equal(seed.Transformations.Select(item => item.Name), kit.Transformations.Select(item => item.Name));
            }
        }

        [Fact]
        public void AllSkillsUseEnergyAndIndependentCooldowns()
        {
            foreach (var kit in catalog.Kits)
            {
                var combo = new ComboSystem();
                var loadout = new SkillLoadoutRuntime(kit, combo);
                Assert.False(loadout.TryUseSkill("missing", out _));
                foreach (var skill in kit.Skills)
                {
                    Assert.NotEqual(ElementType.None, skill.Element);
                    Assert.False(loadout.TryUseSkill(skill.Id, out _));
                    combo.GainEnergy(skill.EnergyCost * 2);
                    Assert.True(loadout.TryUseSkill(skill.Id, out var executed));
                    Assert.Same(skill, executed);
                    Assert.Equal(skill.EnergyCost, combo.Energy);
                    Assert.False(loadout.TryUseSkill(skill.Id, out _));
                    Assert.Equal(skill.CooldownSeconds, loadout.CooldownRemaining(skill.Id), 4);
                    loadout.Tick(skill.CooldownSeconds);
                    Assert.True(loadout.TryUseSkill(skill.Id, out _));
                    Assert.Equal(0, combo.Energy);
                }
            }
        }

        [Theory]
        [InlineData("shinkai", "canhao-de-raios", false)]
        [InlineData("thomas", "disparo-do-orgulho", true)]
        public void PersonalUltimateCanFinishNaturallyOrBeSkipped(string id, string ultimateId, bool skip)
        {
            var combo = new ComboSystem();
            var loadout = new SkillLoadoutRuntime(catalog.FindKit(id), combo);
            Assert.False(loadout.SkipUltimateCutscene());
            Assert.False(loadout.TryUseUltimate(ultimateId, out _));
            combo.GainGauge(combo.MaxGauge);
            Assert.False(loadout.TryUseUltimate("cataclismo", out _));
            Assert.True(loadout.TryUseUltimate(ultimateId, out var ultimate));
            Assert.True(ultimate.CanSkipCutscene);
            Assert.Equal(1.2f, loadout.CutsceneRemaining);
            Assert.Equal(0, combo.Gauge);
            loadout.Tick(.6f);
            Assert.Same(ultimate, loadout.ActiveUltimate);
            if (skip) Assert.True(loadout.SkipUltimateCutscene());
            else loadout.Tick(.6f);
            Assert.Null(loadout.ActiveUltimate);
            Assert.Equal(0, loadout.CutsceneRemaining);
            Assert.False(loadout.SkipUltimateCutscene());
        }

        [Fact]
        public void AllFormsApplyAffinityBonusesAndExpire()
        {
            foreach (var kit in catalog.Kits)
            foreach (var form in kit.Transformations)
            {
                var combo = new ComboSystem(maxEnergy: 200);
                var loadout = new SkillLoadoutRuntime(kit, combo);
                Assert.False(loadout.TryTransform(form.Id));
                Assert.Equal(1, loadout.SpeedMultiplier);
                combo.GainEnergy(200);
                Assert.False(loadout.TryTransform("missing"));
                Assert.True(loadout.TryTransform(form.Id));
                Assert.False(loadout.TryTransform(form.Id));
                Assert.NotEqual(ElementType.None, form.Element);
                Assert.True(loadout.DamageMultiplier > 1);
                Assert.True(loadout.SpeedMultiplier > 1);
                loadout.Tick(form.DurationSeconds + 5);
                Assert.Null(loadout.ActiveTransformation);
                Assert.Equal(1, loadout.DamageMultiplier);
                Assert.Equal(200 - form.EnergyCost - form.DurationSeconds * form.EnergyDrainPerSecond, combo.Energy, 4);
            }
        }

        [Fact]
        public void FormsEndEarlyIfEnergyRunsOut()
        {
            var combo = new ComboSystem();
            var loadout = new SkillLoadoutRuntime(catalog.FindKit("kaiser"), combo);
            combo.GainEnergy(22);
            Assert.True(loadout.TryTransform("chamas"));
            loadout.Tick(.5f);
            Assert.Null(loadout.ActiveTransformation);
            Assert.Equal(0, combo.Energy);
            Assert.Throws<ArgumentOutOfRangeException>(() => loadout.Tick(float.NaN));
        }
    }
}
