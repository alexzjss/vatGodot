using System;
using System.IO;
using System.Linq;
using VAT.Core.Combat;
using VAT.Core.Story;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class PrologueSliceTests
    {
        [Fact]
        public void PlaysAllThreeProloguesAndFirstBattleToVictory()
        {
            var campaign = LoadCampaign();
            var intro = campaign.Acts[0].Chapters.SelectMany(chapter => chapter.Dialogue).ToArray();
            var flow = LoadSlice(campaign);
            Assert.Equal("prologo-a", flow.CurrentChapter.Id);
            Assert.False(flow.Retry());
            foreach (var node in intro)
            {
                Assert.Equal(PrologueSliceState.IntroDialogue, flow.State);
                Assert.Same(node, flow.CurrentDialogue);
                Assert.True(flow.AdvanceDialogue());
            }

            Assert.Equal(PrologueSliceState.BattleActive, flow.State);
            Assert.Equal("ataque-ao-bunker", flow.Battle.Id);
            Assert.Equal("Ômega", flow.Opponent.Name);
            Assert.Equal(new[] { "shinkai", "thomas", "mikhail" }, flow.Party.Heroes.Select(hero => hero.Id));
            Assert.Equal(PartyCombatController.BossHealth(80), flow.Boss.MaxHealth);
            Assert.Null(flow.CurrentDialogue);
            Assert.False(flow.AdvanceDialogue());

            var hero = flow.Party.ActiveHero;
            Assert.True(hero.Combat.TryStartGuard());
            flow.Tick(.06f);
            Assert.Equal(HitResult.PerfectParry, hero.Combat.ReceiveHit(18, 10));
            hero.Combat.FinishAction();
            while (flow.State == PrologueSliceState.BattleActive)
            {
                Assert.Equal(ComboStrike.Light, hero.Combo.Attack(ComboInput.Light));
                Assert.True(hero.Combat.TryStartAction(CombatState.GroundCombo));
                Assert.NotEqual(HitResult.Ignored, flow.Boss.ReceiveHit(18, 0));
                hero.Combat.FinishAction();
                flow.Boss.FinishAction();
                hero.Combo.ResetChain();
                flow.Tick(.4f);
            }

            Assert.Equal(PrologueSliceState.Victory, flow.State);
            Assert.False(flow.Retry());
        }

        [Fact]
        public void DefeatThenRetryRestoresResourcesAndSkipsTheIntro()
        {
            var flow = LoadSlice(LoadCampaign());
            while (flow.AdvanceDialogue()) { }
            flow.Boss.ReceiveHit(18, 0);
            Assert.False(flow.ForfeitKnockedDownParty());

            for (var index = 0; index < flow.Party.Heroes.Count; index++)
            {
                if (index > 0) Assert.True(flow.Party.TrySwap(index));
                var hero = flow.Party.ActiveHero;
                hero.Combo.GainGauge(40);
                hero.Combat.ReceiveHit(100, 0);
                flow.Tick(.4f);
                Assert.Equal(PrologueSliceState.BattleActive, flow.State);
                Assert.True(hero.Combat.TryRise());
                hero.Combat.FinishAction();
                hero.Combat.ReceiveHit(100, 0);
            }

            flow.Tick(.4f);
            Assert.Equal(PrologueSliceState.Defeat, flow.State);
            Assert.True(flow.Retry());
            Assert.Equal(PrologueSliceState.BattleActive, flow.State);
            Assert.Null(flow.CurrentDialogue);
            Assert.Equal("shinkai", flow.Party.ActiveHero.Id);
            Assert.Equal(flow.Boss.MaxHealth, flow.Boss.Health);
            Assert.All(flow.Party.Heroes, hero =>
            {
                Assert.Equal(hero.Combat.MaxHealth, hero.Combat.Health);
                Assert.Equal(0f, hero.Combo.Gauge);
                Assert.False(hero.Combat.HasRisen);
            });
        }

        [Fact]
        public void ADownedTrioCanForfeitInsteadOfUsingRise()
        {
            var flow = LoadSlice(LoadCampaign());
            while (flow.AdvanceDialogue()) { }
            foreach (var hero in flow.Party.Heroes) hero.Combat.ReceiveHit(hero.Combat.MaxHealth, 0);
            flow.Tick(.4f);
            Assert.Equal(PrologueSliceState.BattleActive, flow.State);
            Assert.True(flow.ForfeitKnockedDownParty());
            Assert.Equal(PrologueSliceState.Defeat, flow.State);
            Assert.True(flow.Retry());
        }

        [Fact]
        public void RejectsAnEmptyPrologueOrAnIncompleteBattleCatalog()
        {
            var campaign = LoadCampaign();
            var kits = LoreSeedLoader.LoadTrioKitFile(PathTo("trio_kit"));
            var battles = LoreSeedLoader.LoadBattlesFile(PathTo("battles_full"));
            Assert.Throws<ArgumentException>(() => LoadSlice(new CampaignModel(Array.Empty<CampaignAct>())));
            Assert.Throws<ArgumentException>(() => new PrologueSliceFlow(campaign, kits, Array.Empty<BattleSeed>()));
            Assert.Throws<ArgumentException>(() =>
                new PrologueSliceFlow(campaign, kits.Take(2).ToArray(), battles));
        }

        private static CampaignModel LoadCampaign() => LoreSeedLoader.LoadCampaignFile(PathTo("campaign_full"));

        private static PrologueSliceFlow LoadSlice(CampaignModel campaign) =>
            new PrologueSliceFlow(campaign, LoreSeedLoader.LoadTrioKitFile(PathTo("trio_kit")),
                LoreSeedLoader.LoadBattlesFile(PathTo("battles_full")));

        private static string PathTo(string name) =>
            Path.Combine(AppContext.BaseDirectory, "Seed", name + ".json");
    }
}
