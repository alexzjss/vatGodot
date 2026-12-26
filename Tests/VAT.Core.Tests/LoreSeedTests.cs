using System;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using VAT.Core.Story;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class LoreSeedTests
    {
        [Fact]
        public void LoadsTheTrioAndKeepsKaiserDistinctFromTheFlameYaksha()
        {
            var kits = LoreSeedLoader.LoadTrioKitFile(SeedPath("trio_kit"));
            Assert.Equal(new[] { "shinkai", "thomas", "mikhail" }, kits.Where(kit => !kit.IsGuest).Select(kit => kit.Id));
            Assert.Contains(kits.Single(kit => kit.Id == "mikhail").Weapons, item => item.Name == "Kazerehai");
            Assert.Contains(kits.Single(kit => kit.Id == "mikhail").Weapons, item => item.Name == "Star Cutter");
            Assert.Contains(kits.Single(kit => kit.Id == "thomas").Weapons, item => item.Name == "Lança da Criação");
            Assert.Contains(kits.Single(kit => kit.Id == "shinkai").Weapons, item => item.Name == "Espada Celeste do Trovão");
            var kaiser = kits.Single(kit => kit.Id == "kaiser");
            Assert.Equal("Kaiser Salazar", kaiser.Name);
            Assert.Contains(kaiser.Weapons, item => item.Name == "Manoplas da Chama Primordial");
            Assert.All(kits.Where(kit => kit.Id != "kaizer"), kit =>
            {
                Assert.NotEmpty(kit.Skills);
                Assert.NotEmpty(kit.Ultimates);
                Assert.NotEmpty(kit.Transformations);
                Assert.NotEmpty(kit.Outfits);
            });
            var yaksha = kits.Single(kit => kit.Id == "kaizer");
            Assert.Contains(yaksha.Skills, item => item.Name == "Amaterasu");
            Assert.Empty(yaksha.Ultimates);
        }

        [Fact]
        public void LoadsBattlesWithArenaPhasesBossHierarchyAndMechanics()
        {
            var battles = LoreSeedLoader.LoadBattlesFile(SeedPath("battles_full"));
            Assert.Equal(22, battles.Count);
            Assert.Contains(battles, battle => battle.Id == "ataque-ao-bunker");
            Assert.Contains(battles, battle => battle.Id == "ritual-de-ouroboros");
            Assert.Contains(battles, battle => battle.Id == "torre-de-babel");
            Assert.Contains(battles, battle => battle.Id == "rhadamanthus-e-sirius");
            Assert.All(battles, battle =>
            {
                Assert.NotEmpty(battle.Arena);
                Assert.True(battle.PhaseCount >= 1);
                Assert.NotEmpty(battle.Bosses);
                Assert.NotEmpty(battle.Mechanics);
            });
            var prison = battles.Single(battle => battle.Id == "prisao-subterranea");
            Assert.Equal(3, prison.PhaseCount);
            Assert.Contains(prison.Bosses, boss => boss.Name == "Módulo T (X09)");
            var akademia = battles.Single(battle => battle.Id == "azazel-na-akademia");
            Assert.Contains(akademia.Bosses, boss => boss.Name.StartsWith("Cronos", StringComparison.Ordinal)
                && boss.Tier == "Supremo");
            Assert.Contains("selos", akademia.Mechanics);
            Assert.Contains("DEMONIOS_E_HIERARQUIA.md", akademia.Sources);
        }

        [Fact]
        public void LoadsCampaignInOrderWithStagedDialogueAndTraceableLogAdaptations()
        {
            var campaign = LoreSeedLoader.LoadCampaignFile(SeedPath("campaign_full"));
            Assert.Equal(11, campaign.Acts.Count);
            Assert.Equal(68, campaign.Chapters.Count);
            Assert.Equal(new[] { "prologo-a", "prologo-b", "prologo-c" },
                campaign.Acts[0].Chapters.Select(chapter => chapter.Id));
            Assert.Equal("prologo-a", campaign.NextChapter.Id);
            Assert.True(campaign.TryComplete("prologo-a"));
            Assert.Equal("prologo-b", campaign.NextChapter.Id);
            Assert.Equal("1.1", campaign.Acts[1].Chapters[0].Id);
            Assert.All(campaign.Acts.Take(10), act => Assert.False(act.IsPlanned));
            Assert.Equal("10.4", campaign.Acts[10].Chapters.Last().Id);
            Assert.True(campaign.Acts[10].IsPlanned);

            var dialogue = campaign.Chapters.SelectMany(chapter => chapter.Dialogue).ToArray();
            Assert.All(campaign.Chapters, chapter => Assert.NotEmpty(chapter.Dialogue));
            Assert.All(dialogue, line =>
            {
                Assert.NotNull(line.LeftSpeakers);
                Assert.NotNull(line.RightSpeakers);
                Assert.NotEmpty(line.LocationId);
                Assert.NotEmpty(line.Text);
                Assert.NotEmpty(line.SourceChannel);
            });
            foreach (var channel in new[] { "main", "shinkai", "thomas", "mikhail", "kaiser" })
                Assert.Contains(dialogue, line => line.SourceChannel == channel && line.SourceTimestamp != null);

            var promise = Assert.Single(dialogue, line => line.SourceTimestamp == "2022-02-10T15:37:27");
            Assert.Equal("rpg-antigo-3", promise.SourceChannel);
            Assert.Equal("refugio-de-azrael", promise.LocationId);
            Assert.Equal(new[] { "shinkai" }, promise.LeftSpeakers);
            Assert.Equal(new[] { "azrael" }, promise.RightSpeakers);
            Assert.Contains("Me prometa", promise.Text);
            Assert.False(promise.IsNarration);
        }

        [Fact]
        public void LoreLoadersAllowEmptyCatalogsButRejectInvalidDocuments()
        {
            Assert.Empty(LoreSeedLoader.LoadTrioKitJson("{\"schemaVersion\":1,\"characters\":[]}"));
            Assert.Empty(LoreSeedLoader.LoadBattlesJson("{\"schemaVersion\":1,\"battles\":[]}"));
            Assert.Null(LoreSeedLoader.LoadCampaignJson("{\"schemaVersion\":1,\"acts\":[]}").NextChapter);
            Assert.Throws<ArgumentException>(() => LoreSeedLoader.LoadTrioKitJson(" "));
            Assert.Throws<ArgumentException>(() => LoreSeedLoader.LoadBattlesJson(null));
            Assert.Throws<ArgumentException>(() => LoreSeedLoader.LoadCampaignJson(""));
            Assert.Throws<SerializationException>(() =>
                LoreSeedLoader.LoadTrioKitJson("{\"schemaVersion\":2,\"characters\":[]}"));
            Assert.Throws<SerializationException>(() =>
                LoreSeedLoader.LoadBattlesJson("{\"schemaVersion\":1}"));
            Assert.Throws<SerializationException>(() => LoreSeedLoader.LoadCampaignJson(
                "{\"schemaVersion\":1,\"acts\":[{\"id\":\"act\",\"title\":\"Act\",\"planned\":false,\"chapters\":["
                + "{\"id\":\"chapter\",\"title\":\"Chapter\",\"dialogue\":[{\"LeftSpeakers\":[],\"RightSpeakers\":[],"
                + "\"LocationId\":\"place\",\"Text\":\"Line\",\"IsNarration\":true}]}]}]}"));
        }

        private static string SeedPath(string name) =>
            Path.Combine(AppContext.BaseDirectory, "Seed", name + ".json");
    }
}
