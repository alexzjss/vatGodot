using System;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using VAT.Core.Story;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class CampaignStoryTests
    {
        private static readonly string[] Heroes = { "shinkai", "mikhail", "thomas" };

        private static CampaignModel LoadCampaign() => LoreSeedLoader.LoadCampaignFile(
            Path.Combine(AppContext.BaseDirectory, "Seed", "campaign_full.json"));

        [Fact]
        public void ProloguesAndFirstThreeActsHaveStagedScenesAndAnchoredQuestSteps()
        {
            var campaign = LoadCampaign();
            var chapters = campaign.Acts.Take(4).SelectMany(act => act.Chapters).ToArray();
            Assert.Equal(new[] { "prologo-a", "prologo-b", "prologo-c" }
                .Concat(Enumerable.Range(1, 5).Select(number => "1." + number))
                .Concat(Enumerable.Range(1, 8).Select(number => "2." + number))
                .Concat(Enumerable.Range(1, 8).Select(number => "3." + number)),
                chapters.Select(chapter => chapter.Id));
            Assert.Equal(new[] { "shinkai" }, chapters[0].PlayableHeroes);
            Assert.Equal(new[] { "mikhail" }, chapters[1].PlayableHeroes);
            Assert.Equal(new[] { "thomas" }, chapters[2].PlayableHeroes);
            Assert.All(chapters.Skip(3), chapter => Assert.True(chapter.EntryRequiresArrival));

            foreach (var chapter in chapters)
            {
                Assert.NotEmpty(chapter.EntryCutsceneId);
                Assert.NotEmpty(chapter.EntryLocationId);
                Assert.NotEmpty(chapter.PlayableHeroes);
                Assert.All(chapter.PlayableHeroes, hero => Assert.Contains(hero, Heroes));
                Assert.True(chapter.Dialogue.Count >= 5, chapter.Id);
                Assert.Contains(chapter.Dialogue, line => line.IsNarration);
                Assert.Contains(chapter.Dialogue, line => line.LeftSpeakers.Count > 0 && line.RightSpeakers.Count > 0);
                Assert.Contains(chapter.Dialogue, line => !line.IsNarration && Heroes.Contains(line.ActiveSpeaker));
                Assert.Equal(StoryFlowPhase.Cutscene, chapter.Transitions.First().From);
                Assert.Equal(StoryFlowPhase.Complete, chapter.Transitions.Last().To);
                Assert.Contains(chapter.Transitions, item => item.To == StoryFlowPhase.Exploration && item.SeamlessInWorld);
                Assert.Contains(chapter.Objectives, item => item.Kind == ChapterObjectiveKind.Investigate);
                Assert.Contains(chapter.Objectives, item => item.Kind == ChapterObjectiveKind.Explore);
                Assert.Contains(chapter.Objectives, item => item.Kind == ChapterObjectiveKind.Dialogue);
                Assert.All(chapter.Objectives, item =>
                {
                    Assert.NotEmpty(item.Description);
                    Assert.NotEmpty(item.TargetId);
                    Assert.NotEmpty(item.WorldAnchorId);
                });
                foreach (var line in chapter.Dialogue)
                {
                    Assert.All(line.LeftSpeakers, hero =>
                        Assert.True(Heroes.Contains(hero) || (chapter.Id == "3.8" && hero == "kaiser"), hero));
                    Assert.All(line.RightSpeakers, actor => Assert.DoesNotContain(actor, Heroes));
                    if (line.IsNarration) Assert.Null(line.ActiveSpeaker);
                    else Assert.Contains(line.ActiveSpeaker, line.LeftSpeakers.Concat(line.RightSpeakers));
                    Assert.NotEmpty(line.CameraCue);
                    var transition = Assert.Single(chapter.Transitions, item => item.To == line.Phase);
                    Assert.True(transition.SeamlessInWorld);
                    Assert.Equal(transition.WorldAnchorId, line.WorldAnchorId);
                }
                if (chapter.Transitions.First().To == StoryFlowPhase.Exploration)
                    Assert.Equal(chapter.Objectives.Last(item => item.Phase == StoryFlowPhase.Exploration).WorldAnchorId,
                        chapter.Transitions.Single(item => item.To == StoryFlowPhase.Dialogue).WorldAnchorId);
                if (chapter.BattleId != null)
                {
                    Assert.Equal(chapter.BattleId, Assert.Single(chapter.Objectives, item =>
                        item.Kind == ChapterObjectiveKind.Battle).TargetId);
                    Assert.Contains(chapter.Transitions, item => item.To == StoryFlowPhase.Battle);
                }
            }
            Assert.Contains(chapters, chapter => chapter.BattleId == null);
            Assert.Contains(chapters.SelectMany(chapter => chapter.Transitions), item => item.RequiresArrival && item.SeamlessInWorld);
            var decisions = chapters.SelectMany(chapter => chapter.Decisions).ToArray();
            Assert.Contains(decisions, item => item.Phase == StoryFlowPhase.PostBattle);
            Assert.All(decisions, item =>
            {
                Assert.True(item.Options.Count >= 2);
                Assert.All(item.Options, option => Assert.NotEmpty(option.Flag));
            });
        }

        [Fact]
        public void FlowGatesChoicesAndInWorldQuestStepsThenResumesBattleAndAdvances()
        {
            var campaign = LoadCampaign();
            var flow = new CampaignFlowController(campaign);
            Assert.Equal("prologo-a", flow.CurrentChapter.Id);
            Assert.Equal("domino-city", flow.CurrentWorldAnchorId);
            Assert.Equal(StoryFlowPhase.Cutscene, flow.CurrentPhase);
            Assert.False(flow.TryFinishDialogue());
            Assert.False(flow.TryResolveBattle(true));
            Assert.True(flow.TryFinishCutscene());
            Assert.Equal(StoryFlowPhase.Dialogue, flow.CurrentPhase);
            Assert.True(flow.IncomingTransition.SeamlessInWorld);

            var decision = Assert.Single(flow.ActiveDecisions);
            Assert.False(flow.TryFinishDialogue());
            Assert.False(flow.TryRecordDecision(decision.Id, "missing"));
            var option = decision.Options[0];
            Assert.True(flow.TryRecordDecision(decision.Id, option.Id));
            Assert.False(flow.TryRecordDecision(decision.Id, decision.Options[1].Id));
            Assert.True(flow.TryFinishDialogue());
            Assert.Equal(StoryFlowPhase.Exploration, flow.CurrentPhase);
            Assert.True(flow.Save.IsObjectiveComplete("prologo-a", "conversa"));

            Assert.Equal("investigar", flow.ActiveObjective.Id);
            Assert.False(flow.TryFinishExploration());
            Assert.False(flow.TryInteract("entrada-arvore", "arvore-da-floresta"));
            Assert.False(flow.TryInteract("ponte-domino", "arvore-da-floresta"));
            Assert.True(flow.CanInteract("ponte-domino", "domino-city"));
            Assert.True(flow.TryInteract("ponte-domino", "domino-city"));
            Assert.Equal("interagir", flow.ActiveObjective.Id);
            flow = new CampaignFlowController(campaign, StorySaveState.FromJson(flow.Save.ToJson()));
            Assert.Equal("interagir", flow.ActiveObjective.Id);
            Assert.False(flow.CanInteract("ponte-domino", "domino-city"));
            Assert.True(flow.TryInteract("entrada-arvore", "arvore-da-floresta"));
            Assert.Null(flow.ActiveObjective);
            Assert.True(flow.TryFinishExploration());
            Assert.Equal(StoryFlowPhase.Battle, flow.CurrentPhase);
            Assert.Equal("arvore-da-floresta", flow.CurrentWorldAnchorId);
            Assert.Equal("nightslasher", flow.ActiveObjective.TargetId);
            Assert.False(flow.TryResolveBattle(false));
            Assert.Empty(flow.Save.CompletedChapters);
            flow = new CampaignFlowController(campaign, StorySaveState.FromJson(flow.Save.ToJson()));
            Assert.True(flow.TryResolveBattle(true));
            Assert.Equal(StoryFlowPhase.PostBattle, flow.CurrentPhase);
            Assert.True(flow.Save.IsObjectiveComplete("prologo-a", "confronto"));
            Assert.True(flow.TryFinishDialogue());
            Assert.Equal(new[] { "prologo-a" }, flow.Save.CompletedChapters);
            Assert.Equal("prologo-b", flow.CurrentChapter.Id);
            Assert.Equal(StoryFlowPhase.Cutscene, flow.CurrentPhase);
            Assert.Equal(option.Id, flow.Save.Decisions[decision.Id]);
            Assert.Equal(new[] { option.Flag }, flow.Save.Flags);
        }

        [Fact]
        public void AuthoredAndLegacyChaptersCanAllReachCampaignCompletion()
        {
            var campaign = LoadCampaign();
            var flow = new CampaignFlowController(campaign);
            foreach (var chapter in campaign.Chapters)
            {
                Assert.Same(chapter, flow.CurrentChapter);
                do
                {
                    flow = new CampaignFlowController(campaign, StorySaveState.FromJson(flow.Save.ToJson()));
                    foreach (var decision in flow.ActiveDecisions.ToArray())
                        Assert.True(flow.TryRecordDecision(decision.Id, decision.Options[0].Id));
                    switch (flow.CurrentPhase)
                    {
                        case StoryFlowPhase.Cutscene:
                            Assert.Equal(chapter.EntryRequiresArrival, flow.RequiresWorldArrival);
                            Assert.True(flow.TryFinishCutscene());
                            break;
                        case StoryFlowPhase.Dialogue:
                        case StoryFlowPhase.PostBattle:
                            Assert.True(flow.TryFinishDialogue());
                            break;
                        case StoryFlowPhase.Exploration:
                            while (flow.ActiveObjective is ChapterObjective step)
                                Assert.True(flow.TryInteract(step.TargetId, step.WorldAnchorId));
                            Assert.True(flow.TryFinishExploration());
                            break;
                        case StoryFlowPhase.Battle:
                            Assert.True(flow.TryResolveBattle(true));
                            break;
                        default:
                            Assert.Fail("A campanha terminou antes de concluir " + chapter.Id);
                            break;
                    }
                } while (flow.CurrentChapter == chapter);
            }
            Assert.Equal(StoryFlowPhase.Complete, flow.CurrentPhase);
            Assert.Null(flow.CurrentChapter);
            Assert.Equal(68, flow.Save.CompletedChapters.Count);
            Assert.Equal(flow.Save.ToJson(), StorySaveState.FromJson(flow.Save.ToJson()).ToJson());
        }

        [Fact]
        public void AnEmptyCampaignHasAValidCompletedSaveAndCannotProgress()
        {
            var flow = new CampaignFlowController(new CampaignModel(Array.Empty<CampaignAct>()));
            var state = StorySaveState.FromJson(flow.Save.ToJson());
            Assert.Null(state.CurrentChapterId);
            Assert.Equal(StoryFlowPhase.Complete, state.CurrentPhase);
            Assert.Empty(state.CompletedObjectives);
            Assert.Empty(state.Decisions);
            Assert.Empty(state.Flags);
            Assert.Null(flow.ActiveObjective);
            Assert.Null(flow.CurrentWorldAnchorId);
            Assert.False(flow.RequiresWorldArrival);
            Assert.False(flow.TryFinishCutscene());
            Assert.False(flow.TryFinishDialogue());
            Assert.False(flow.TryFinishExploration());
            Assert.False(flow.TryResolveBattle(true));
            Assert.False(flow.TryInteract("test", "test"));
        }

        [Theory]
        [InlineData("null")]
        [InlineData("{}")]
        [InlineData("{broken")]
        [InlineData("{\"version\":2,\"currentChapterId\":null,\"currentPhase\":0,\"completedChapters\":[],\"completedObjectives\":[],\"decisions\":{},\"flags\":[]}")]
        [InlineData("{\"version\":1,\"currentChapterId\":null,\"currentPhase\":900,\"completedChapters\":[],\"completedObjectives\":[],\"decisions\":{},\"flags\":[]}")]
        public void MalformedOrIncompatibleSaveJsonIsRejected(string json) =>
            Assert.Throws<SerializationException>(() => StorySaveState.FromJson(json));

        [Fact]
        public void EmptyAndInconsistentSavesAreRejected()
        {
            Assert.Throws<ArgumentException>(() => StorySaveState.FromJson(" "));
            var campaign = LoadCampaign();
            var initial = new CampaignFlowController(campaign).Save.ToJson();
            Assert.Throws<SerializationException>(() => StorySaveState.FromJson(initial + "x"));
            var incorrectChapter = StorySaveState.FromJson(initial.Replace("prologo-a", "prologo-b"));
            Assert.Throws<SerializationException>(() => new CampaignFlowController(campaign, incorrectChapter));

            const string invalidProgress = "{\"version\":1,\"currentChapterId\":\"prologo-a\",\"currentPhase\":3," +
                "\"completedChapters\":[],\"completedObjectives\":[\"prologo-a/interagir\"],\"decisions\":{},\"flags\":[]}";
            Assert.Throws<SerializationException>(() => new CampaignFlowController(campaign, StorySaveState.FromJson(invalidProgress)));
        }

        [Theory]
        [InlineData("{\"from\":\"Battle\",\"to\":\"Complete\"}")]
        [InlineData("{\"from\":\"Dialogue\",\"to\":\"900\"}")]
        [InlineData("{\"from\":\"Dialogue\",\"to\":\"Complete\",\"seamlessInWorld\":true}")]
        public void InvalidTransitionChainsAreRejected(string transition)
        {
            var json = "{\"schemaVersion\":1,\"acts\":[{\"id\":\"test\",\"title\":\"Test\",\"planned\":false," +
                "\"chapters\":[{\"id\":\"test\",\"title\":\"Test\",\"dialogue\":[],\"transitions\":[" + transition + "]}]}]}";
            Assert.Throws<SerializationException>(() => LoreSeedLoader.LoadCampaignJson(json));
        }
    }
}
