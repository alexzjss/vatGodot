using System;
using System.IO;
using System.Numerics;
using System.Runtime.Serialization;
using VAT.Core.Story;
using VAT.Core.World;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class WorldAndStoryTests
    {
        [Fact]
        public void TrotAndSprintAreGroundModesWithTheApprovedSpeeds()
        {
            var world = new OpenWorldState();
            Assert.Equal(5.5f, OpenWorldState.TrotSpeed);
            Assert.Equal(9f, OpenWorldState.SprintSpeed);
            Assert.Equal(TravelMode.Trot, world.Mode);
            Assert.True(world.TrySetTravelMode(TravelMode.Sprint));
            Assert.True(world.CanAttack);
            Assert.False(world.TrySetTravelMode(TravelMode.Swim));
        }

        [Fact]
        public void DeepWaterForcesSwimmingAndDismountsAHorse()
        {
            var world = new OpenWorldState();
            Assert.True(world.TrySetTravelMode(TravelMode.Horse));
            world.SetDeepWater(true);
            Assert.Equal(TravelMode.Swim, world.Mode);
            Assert.False(world.CanAttack);
            Assert.False(world.CanRideHorse);
            Assert.False(world.TrySetTravelMode(TravelMode.Horse));
            Assert.False(world.TrySetTravelMode(TravelMode.Sprint));
            Assert.True(world.TrySetTravelMode(TravelMode.Swim));
            world.SetDeepWater(false);
            Assert.Equal(TravelMode.Trot, world.Mode);
            Assert.True(world.CanAttack);
            Assert.True(world.TrySetTravelMode(TravelMode.Horse));
        }

        [Fact]
        public void CampAndFastTravelRequireSafeLandAndAKnownDestination()
        {
            var world = new OpenWorldState();
            Assert.Null(world.LastCampId);
            Assert.False(world.TryFastTravel("old-tree"));
            Assert.True(world.TryRestAtCamp("old-tree"));
            Assert.True(world.IsCampDiscovered("old-tree"));
            Assert.True(world.TryRestAtCamp("castle"));
            world.SetInCombat(true);
            Assert.False(world.TryRestAtCamp("road"));
            Assert.False(world.TryFastTravel("old-tree"));
            Assert.False(world.TrySetTravelMode(TravelMode.Horse));
            world.SetInCombat(false);
            world.SetDeepWater(true);
            Assert.False(world.TryFastTravel("old-tree"));
            Assert.Equal("castle", world.LastCampId);
            world.SetDeepWater(false);
            Assert.True(world.TryFastTravel("old-tree"));
            Assert.Equal("old-tree", world.LastCampId);
        }

        [Fact]
        public void DiscoveriesAndCollectiblesAreScopedAndIdempotent()
        {
            var world = new OpenWorldState();
            Assert.False(world.IsRegionDiscovered("ancient-land"));
            Assert.True(world.DiscoverRegion("ancient-land"));
            Assert.False(world.DiscoverRegion("ancient-land"));
            Assert.True(world.IsRegionDiscovered("ancient-land"));
            Assert.True(world.DiscoverDungeon("old-tree"));
            Assert.True(world.IsDungeonDiscovered("old-tree"));
            Assert.False(world.IsCampDiscovered("old-tree"));
            Assert.True(world.Collect("iron-crow-1"));
            Assert.False(world.Collect("iron-crow-1"));
            Assert.True(world.HasCollected("iron-crow-1"));
            Assert.Equal(1, world.CollectibleCount);
            Assert.Throws<ArgumentException>(() => world.Collect(" "));
        }

        [Fact]
        public void TacticalMapTracksOneQuestWaypointAndNormalizesHeading()
        {
            var map = new TacticalMapModel();
            var position = new Vector3(12, 2, 19);
            var region = new MapRegion("nature", "Natureza", Vector3.Zero);
            var camp = new MapPin("camp", "Fogueira", Vector3.Zero, MapPinKind.Camp, region.Id);
            var quest = new MapPin("quest", "A Árvore de Luz", position, MapPinKind.Quest, region.Id);

            Assert.Empty(map.Pins);
            Assert.Null(map.ActiveQuestWaypoint);
            Assert.Throws<ArgumentException>(() => map.AddPin(camp));
            map.AddRegion(region);
            map.AddPin(camp);
            map.AddPin(quest);
            Assert.Equal(2, map.Pins.Count);
            Assert.Same(region, map.Regions[region.Id]);
            map.UpdatePlayer(position, -90);
            Assert.Equal(position, map.PlayerPosition);
            Assert.Equal(270, map.PlayerHeading);
            Assert.False(map.TrySetActiveQuest("missing"));
            Assert.False(map.TrySetActiveQuest("camp"));
            Assert.True(map.TrySetActiveQuest(quest.Id));
            Assert.Same(quest, map.ActiveQuestWaypoint);
            Assert.True(map.RemovePin(quest.Id));
            Assert.Null(map.ActiveQuestWaypoint);
            Assert.False(map.RemovePin(quest.Id));
        }

        [Fact]
        public void LoadsTheActualRosterSeedInOriginalOrder()
        {
            var roster = CampaignModel.LoadRosterFile(Path.Combine(AppContext.BaseDirectory, "Seed", "roster_seed.json"));
            Assert.Equal(new[] { "shinkai", "thomas", "mikhail" }, roster.Heroes);
            Assert.Equal(16, roster.Bosses.Count);
            Assert.Equal("cronos", roster.Bosses[0]);
            Assert.Equal(new[] { "kaizerluz" }, roster.Guests);
        }

        [Fact]
        public void RosterLoaderRejectsInvalidShapesAndAcceptsEmptyGroups()
        {
            Assert.Throws<ArgumentException>(() => CampaignModel.LoadRosterJson(""));
            Assert.Throws<SerializationException>(() =>
                CampaignModel.LoadRosterJson("{\"schemaVersion\":2,\"heroes\":[],\"bosses\":[],\"guests\":[]}"));
            Assert.Throws<SerializationException>(() =>
                CampaignModel.LoadRosterJson("{\"schemaVersion\":1,\"heroes\":[\"a\",\"a\"],\"bosses\":[],\"guests\":[]}"));
            Assert.Throws<SerializationException>(() => CampaignModel.LoadRosterJson("{\"schemaVersion\":1}"));
            var empty = CampaignModel.LoadRosterJson("{\"schemaVersion\":1,\"heroes\":[],\"bosses\":[],\"guests\":[]}");
            Assert.Empty(empty.Heroes);
            Assert.Empty(empty.Bosses);
            Assert.Empty(empty.Guests);
        }

        [Fact]
        public void CampaignKeepsActOrderAndDialogueStaging()
        {
            var line = new DialogueNode(new[] { "shinkai" }, new[] { "cronos" }, "ruins", "Chegamos.", false);
            var narration = new DialogueNode(null, null, "ruins", "A chuva caiu.", true);
            var first = new CampaignChapter("prologue", "Prólogo", new[] { line, narration });
            var second = new CampaignChapter("first-hour", "A Primeira Hora", null);
            var campaign = new CampaignModel(new[]
            {
                new CampaignAct("prologues", "Prólogos", new[] { first }),
                new CampaignAct("act-one", "Ato I", new[] { second })
            });

            Assert.Equal(new[] { "shinkai" }, line.LeftSpeakers);
            Assert.Equal(new[] { "cronos" }, line.RightSpeakers);
            Assert.Equal("ruins", line.LocationId);
            Assert.Equal("Chegamos.", line.Text);
            Assert.False(line.IsNarration);
            Assert.True(narration.IsNarration);
            Assert.Empty(narration.LeftSpeakers);
            Assert.Same(first, campaign.NextChapter);
            Assert.False(campaign.TryComplete(second.Id));
            Assert.True(campaign.TryComplete(first.Id));
            Assert.True(campaign.IsComplete(first.Id));
            Assert.Same(second, campaign.NextChapter);
            Assert.True(campaign.TryComplete(second.Id));
            Assert.Null(campaign.NextChapter);
            Assert.Null(new CampaignModel(Array.Empty<CampaignAct>()).NextChapter);
        }
    }
}
