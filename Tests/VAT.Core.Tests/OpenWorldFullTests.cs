using System;
using System.IO;
using System.Linq;
using System.Numerics;
using System.Runtime.Serialization;
using VAT.Core.Story;
using VAT.Core.World;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class OpenWorldFullTests
    {
        private static readonly string Directory = Path.Combine(AppContext.BaseDirectory, "World");
        private static readonly Lazy<WorldDatabase> World = new Lazy<WorldDatabase>(() => WorldDataLoader.LoadDirectory(Directory));
        private static WorldDatabase Data => World.Value;

        [Fact]
        public void ClimbAndGlideSpendStaminaAndOnlyGroundAllowsRecovery()
        {
            var state = new OpenWorldState();
            Assert.True(state.TrySetTravelMode(TravelMode.Climb));
            state.UpdateStamina(1, false);
            Assert.Equal(86, state.Stamina);
            Assert.True(state.TrySetTravelMode(TravelMode.Glide));
            state.UpdateStamina(1, true, false, false);
            Assert.Equal(74, state.Stamina);
            Assert.True(state.TrySetTravelMode(TravelMode.Climb));
            state.UpdateStamina(10, true);
            Assert.Equal(TravelMode.Trot, state.Mode);
            state.UpdateStamina(1, false, false, false);
            Assert.Equal(0, state.Stamina);
            Assert.False(state.TrySetTravelMode(TravelMode.Climb));
            Assert.False(state.TrySetTravelMode(TravelMode.Glide));
            state.UpdateStamina(1, false, false, true);
            Assert.Equal(22, state.Stamina);
            state.SetDeepWater(true);
            Assert.False(state.TrySetTravelMode(TravelMode.Climb));
            Assert.False(state.TrySetTravelMode(TravelMode.Glide));
            state.UpdateStamina(1, false);
            Assert.Equal(22, state.Stamina);
            state.UpdateStamina(1, true);
            Assert.Equal(13, state.Stamina);
            state.SetDeepWater(false);
            Assert.True(state.TrySetTravelMode(TravelMode.Climb));
            state.SetInCombat(true);
            Assert.Equal(TravelMode.Trot, state.Mode);
            Assert.False(state.TrySetTravelMode(TravelMode.Climb));
        }

        [Fact]
        public void ExplorationHudTracksQuestDistanceMinimapAndTrioIndependentlyOfTacticalTab()
        {
            var state = new OpenWorldState();
            var map = new TacticalMapModel();
            var hud = new OpenWorldHudState(map, state);
            Assert.Null(hud.QuestLabel);
            Assert.Null(hud.QuestDistance);
            Assert.Empty(hud.NearbyPins(20));
            Assert.False(hud.Navigate());
            Assert.Throws<ArgumentOutOfRangeException>(() => hud.NearbyPins(float.NaN));
            map.UpdatePlayer(new Vector3(10, 30, 10), 90);
            map.AddPin(new MapPin("near", "A Árvore de Luz", new Vector3(13, 42, 14), MapPinKind.Quest));
            map.AddPin(new MapPin("far", "Akademia", new Vector3(110, 30, 10), MapPinKind.Quest));
            map.AddPin(new MapPin("secret", "Segredo", new Vector3(11, 30, 10), MapPinKind.Secret));
            map.SetTab(MapTab.Dungeons);
            Assert.True(hud.Navigate());
            Assert.Equal("A Árvore de Luz", hud.QuestLabel);
            Assert.Equal(13f, hud.QuestDistance);
            var item = Assert.Single(hud.NearbyPins(5));
            Assert.Equal("near", item.Pin.Id);
            Assert.Equal(new Vector2(3, 4), item.Offset);
            Assert.Empty(hud.NearbyPins(4));
            Assert.False(hud.Navigate());
            Assert.Null(hud.QuestDistance);
            Assert.Equal(new[] { "Shinkai", "Thomas", "Mikhail" }, OpenWorldHudState.Party);
            Assert.Equal(1, hud.ActiveSlot);
            Assert.True(state.TrySwitchHero("thomas"));
            Assert.Equal(2, hud.ActiveSlot);
            Assert.True(state.TrySwitchHero("mikhail"));
            Assert.Equal(3, hud.ActiveSlot);
        }

        [Fact]
        public void ReferenceDataCoversTheContinuousWorldAndExploration()
        {
            foreach (var nation in new[] { "vento", "metal", "agua", "terra", "natureza", "fogo", "gelo" })
                Assert.Equal(nation, Data.Regions[nation].NationId);
            foreach (var id in new[] { "arvore-de-luz", "akademia", "floresta-proibida", "montanha-da-forja", "piramides-do-egito", "domino-city" })
                Assert.True(Data.Regions.ContainsKey(id), id);
            Assert.Equal(new[] { "d_bunker", "d_cata", "d_engine", "d_ice", "d_well" }, Data.Dungeons.Keys.OrderBy(id => id));
            Assert.All(Data.Dungeons.Values, d =>
            {
                Assert.NotEmpty(d.Rooms);
                Assert.NotEmpty(d.Doors);
                Assert.NotEmpty(d.Puzzles);
                Assert.Contains(d.Rooms.Values, r => r.Enemies.Count != 0);
            });
            Assert.Equal(155, Data.PointsOfInterest.Values.Count(p => p.Kind == WorldPoiKind.IronCrow));
            Assert.All(Enum.GetValues<WorldPoiKind>(), kind => Assert.Contains(Data.PointsOfInterest.Values, poi => poi.Kind == kind));
            Assert.Equal(4, Data.Phases.Count);
            Assert.True(Data.Climates.Count >= 19);
            Assert.Contains(Data.Roads.Values, r => r.Id == "domino-glass-tunnel" && r.Points.Count >= 27);
            Assert.Contains(Data.Roads.Values, r => r.SprintSeconds > 240 && r.SprintSeconds < 420);
            var campaign = LoreSeedLoader.LoadCampaignFile(Path.Combine(AppContext.BaseDirectory, "Seed", "campaign_full.json"));
            Assert.All(Data.PointsOfInterest.Values.Where(p => p.Kind == WorldPoiKind.Mission),
                mission => Assert.Contains(campaign.Chapters, chapter => chapter.Id == mission.Interaction));
        }

        [Theory]
        [InlineData("not JSON")]
        [InlineData("{\"schemaVersion\":2}")]
        [InlineData("{\"schemaVersion\":1,\"pois\":[null]}")]
        [InlineData("{\"schemaVersion\":1,\"pois\":[{\"id\":\"bad\",\"name\":\"bad\",\"kind\":\"12\",\"regionId\":\"natureza\",\"position\":{\"x\":0,\"y\":0,\"z\":0},\"description\":\"bad\"}]}")]
        [InlineData("{\"schemaVersion\":1,\"pois\":[{\"id\":\"bad\",\"name\":\"bad\",\"kind\":\"inn\",\"regionId\":\"unknown\",\"position\":{\"x\":0,\"y\":0,\"z\":0},\"description\":\"bad\"}]}")]
        public void RejectsInvalidOrDanglingData(string pois) => Assert.Throws<SerializationException>(() => WithPois(pois));

        [Fact]
        public void EmptyPoiDocumentKeepsTravelAndMapUsable()
        {
            var pois = File.ReadAllText(Path.Combine(Directory, "world_pois.json"));
            var kept = string.Join(",\n", pois.Split('\n').Where(l => l.Contains("\"id\":\"e_") || l.Contains("\"id\":\"old-tree-cut\""))
                .Select(l => l.Trim().TrimEnd(',')));
            var minimal = WithPois("{\"schemaVersion\":1,\"pois\":[" + kept + "]}");
            var map = new TacticalMapModel();
            map.Populate(minimal);
            map.SetTab(MapTab.Missions);
            Assert.Empty(map.VisiblePins());
            Assert.False(map.TrySelect(""));
        }

        [Fact]
        public void TrioTraversalUsesStaminaAndRespectsWaterAndCombat()
        {
            var state = new OpenWorldState();
            Assert.Equal("shinkai", state.ActiveHeroId);
            Assert.True(state.TrySwitchHero("thomas"));
            Assert.True(state.TrySwitchHero("mikhail"));
            Assert.False(state.TrySwitchHero("other"));
            Assert.Equal("mikhail", state.ActiveHeroId);
            Assert.Equal(5.5f, OpenWorldState.TrotSpeed);
            Assert.Equal(9f, OpenWorldState.SprintSpeed);
            Assert.True(state.TrySetTravelMode(TravelMode.Sprint));
            state.UpdateStamina(10, true);
            Assert.Equal(0, state.Stamina);
            Assert.True(state.StaminaExhausted);
            Assert.Equal(TravelMode.Trot, state.Mode);
            Assert.False(state.TrySetTravelMode(TravelMode.Glide));
            state.UpdateStamina(1, false);
            Assert.True(state.TrySetTravelMode(TravelMode.Glide));
            state.UpdateStamina(1, true, true);
            Assert.Equal(30, state.Stamina);
            state.SetInCombat(true);
            Assert.Equal(TravelMode.Trot, state.Mode);
            Assert.False(state.TrySetTravelMode(TravelMode.Horse));
            state.SetInCombat(false);
            Assert.True(state.TrySetTravelMode(TravelMode.Horse));
            state.SetDeepWater(true);
            Assert.Equal(TravelMode.Swim, state.Mode);
            Assert.False(state.CanAttack);
            Assert.False(state.CanBeHit);
            Assert.False(state.TrySetTravelMode(TravelMode.Glide));
            Assert.Throws<ArgumentOutOfRangeException>(() => state.UpdateStamina(-1, true));
        }

        [Fact]
        public void InnsWaypointsAndResonanceIntegrateWithFastTravel()
        {
            var state = new OpenWorldState();
            var inn = Data.PointsOfInterest.Values.First(p => p.Kind == WorldPoiKind.Inn);
            var sign = Data.PointsOfInterest.Values.First(p => p.Kind == WorldPoiKind.Signpost);
            var tree = Data.PointsOfInterest["ressonancia-arvore-de-luz"];
            var waypoint = Data.PointsOfInterest["marco-akademia"];
            Assert.Null(state.ReadSignpost(inn));
            Assert.Equal(sign.Description, state.ReadSignpost(sign));
            Assert.False(state.TryFastTravel(inn.Id));
            Assert.False(state.TryRestAtInn(sign));
            Assert.True(state.TryRestAtInn(inn));
            Assert.True(state.IsCampDiscovered(inn.Id));
            Assert.True(state.TryActivateDiscovery(tree));
            Assert.False(state.TryActivateDiscovery(tree));
            Assert.True(state.IsRegionRevealed("natureza"));
            Assert.True(state.TryActivateDiscovery(waypoint));
            Assert.True(state.TryFastTravel(waypoint.Id));
            state.SetInCombat(true);
            Assert.False(state.TryFastTravel(inn.Id));
            Assert.False(state.TryRestAtInn(inn));
            Assert.False(state.TryActivateDiscovery(null));
        }

        [Fact]
        public void SecretsCheckToolAndHeroAndCountNightCrowsOnlyOnce()
        {
            var state = new OpenWorldState();
            var fire = Data.PointsOfInterest["fires"];
            Assert.False(state.TrySolveSecret(fire, "fires", true));
            Assert.True(state.TrySolveSecret(Data.PointsOfInterest["yard"], "yard", false));
            Assert.True(state.HasTool("archote"));
            Assert.False(state.TrySolveSecret(fire, "foo", true));
            Assert.True(state.TrySolveSecret(fire, "fires", false));
            Assert.False(state.TrySolveSecret(fire, "fires", false));
            var mill = Data.PointsOfInterest["mill"];
            Assert.False(state.TrySolveSecret(mill, "mill", false));
            state.TrySwitchHero("mikhail");
            Assert.True(state.TrySolveSecret(mill, "mill", false));
            var crow = Data.PointsOfInterest.Values.First(p => p.Kind == WorldPoiKind.IronCrow && p.NightOnly);
            Assert.False(state.TryCollectIronCrow(crow, false));
            Assert.True(state.TryCollectIronCrow(crow, true));
            Assert.False(state.TryCollectIronCrow(crow, true));
            Assert.Equal(1, state.IronCrowCount);
        }

        [Fact]
        public void DungeonDoorsBlockPrematureVisitsAndProgressSurvivesReturning()
        {
            var state = new OpenWorldState();
            var dungeon = Data.Dungeons["d_bunker"];
            Assert.False(state.TryEnterDungeon(dungeon));
            var entrance = Data.PointsOfInterest[dungeon.RequiredSecret];
            Assert.True(state.TrySolveSecret(entrance, entrance.Interaction, false));
            Assert.True(state.TryEnterDungeon(dungeon));
            Assert.False(state.TryEnterDungeonRoom(dungeon.Doors.Last().RoomId));
            Assert.False(state.TryEnterDungeonRoom("missing"));
            Assert.False(state.TryRestAtCamp("camp-hunt"));
            Assert.False(state.TrySolveDungeonPuzzle("b_bells"));
            foreach (var room in dungeon.Rooms.Values)
            {
                Assert.True(state.TryEnterDungeonRoom(room.Id));
                var puzzles = dungeon.Puzzles.Values.Where(p => p.RoomId == room.Id).ToArray();
                if (puzzles.Length > 0 || room.Enemies.Count > 0 || room.Boss != null) Assert.False(state.TryClearDungeonRoom());
                foreach (var puzzle in puzzles) Assert.True(state.TrySolveDungeonPuzzle(puzzle.Id));
                Assert.False(state.TryRecordDungeonEnemyDefeat("unknown-enemy"));
                foreach (var enemy in room.Enemies) Assert.True(state.TryRecordDungeonEnemyDefeat(enemy));
                if (room.Boss != null) Assert.True(state.TryRecordDungeonEnemyDefeat(room.Boss));
                Assert.True(state.TryClearDungeonRoom());
            }
            Assert.True(state.IsDungeonCleared(dungeon.Id));
            Assert.True(state.TryLeaveDungeon());
            Assert.True(state.TryEnterDungeon(dungeon));
            Assert.True(state.IsDungeonRoomCleared(dungeon.Id, dungeon.Doors.Last().RoomId));
            Assert.True(state.TryEnterDungeonRoom(dungeon.Doors.Last().RoomId));
        }

        [Fact]
        public void DungeonStoneSequenceMustBeCompletedInOrder()
        {
            var state = new OpenWorldState();
            var dungeon = Data.Dungeons["d_cata"];
            var entrance = Data.PointsOfInterest[dungeon.RequiredSecret];
            Assert.True(state.TrySwitchHero("thomas"));
            Assert.True(state.TrySolveSecret(entrance, entrance.Interaction, false));
            Assert.True(state.TryEnterDungeon(dungeon));
            var puzzle = dungeon.Puzzles["c_stones"];
            Assert.False(state.TryEnterDungeonRoom(puzzle.RoomId));
            var tombs = dungeon.Puzzles["c_tombs"];
            Assert.True(state.TryEnterDungeonRoom(tombs.RoomId));
            Assert.True(state.TrySolveDungeonPuzzle(tombs.Id));
            Assert.True(state.TryEnterDungeonRoom(puzzle.RoomId));
            Assert.False(state.TrySolveDungeonPuzzle(puzzle.Id));
            Assert.False(state.TrySolveDungeonPuzzle(puzzle.Id, Array.Empty<int>()));
            Assert.False(state.TrySolveDungeonPuzzle(puzzle.Id, new[] { 2, 0, 4, 3, 1 }));
            Assert.True(state.TrySolveDungeonPuzzle(puzzle.Id, new[] { 2, 4, 0, 3, 1 }));
        }

        [Fact]
        public void OpenWaterUsesGroundDepthButDominoCityRemainsWalkable()
        {
            var sea = Data.Terrain[0].Bounds;
            Assert.True(Data.WaterDepth(sea.MinX, sea.MinZ) > 1.15f);
            var highland = Data.Regions["akademia"].Center;
            Assert.Equal(0, Data.WaterDepth(highland.X, highland.Z));
            var city = Data.Regions["domino-city"].Center;
            Assert.Equal(0, Data.WaterDepth(city.X, city.Z));
            Assert.Throws<SerializationException>(() => Data.WaterDepth(float.NaN, 0));
        }

        [Fact]
        public void DominoTunnelDeckClearsTheStreamedTerrainAcrossTheDescent()
        {
            const int spacing = 4;
            var road = Data.Roads["domino-glass-tunnel"];
            for (var i = 1; i < road.Points.Count; i++)
            {
                var a = road.Points[i - 1].Position;
                var b = road.Points[i].Position;
                var across = Vector3.Normalize(Vector3.Cross(b - a, Vector3.UnitY));
                for (var t = 0f; t <= 1; t += .125f)
                {
                    var center = Vector3.Lerp(a, b, t);
                    Assert.Equal(0, Data.WaterDepth(center.X, center.Z));
                    foreach (var offset in new[] { -road.HalfWidth, 0, road.HalfWidth })
                    {
                        var point = center + across * offset;
                        var x = MathF.Floor(point.X / spacing) * spacing;
                        var z = MathF.Floor(point.Z / spacing) * spacing;
                        for (var dx = 0; dx <= spacing; dx += spacing)
                        for (var dz = 0; dz <= spacing; dz += spacing)
                            Assert.True(Data.Elevation(x + dx, z + dz) < point.Y,
                                $"Terrain vertex ({x + dx}, {z + dz}) blocks tunnel segment {i} at {point}.");
                    }
                }
            }
            var descent = road.Points[16];
            Assert.True(Data.Elevation(descent.X + 35, descent.Z) > descent.Y + 10);
        }

        [Fact]
        public void StreamingIsDeterministicAndHystereticForRegionsAndPois()
        {
            var region = Data.Regions["akademia"];
            var streamer = new WorldAreaStreamer(Data, 30, 60, 15);
            var center = region.Center.Position;
            var first = streamer.Update(center);
            Assert.Equal("akademia", first.ActiveRegion.Id);
            Assert.Contains(region.Id, first.Loaded);
            Assert.True(first.Loaded.SequenceEqual(first.Loaded.OrderBy(id => id, StringComparer.Ordinal)));
            Assert.Empty(streamer.Update(center).Loaded);
            var poi = Data.PointsOfInterest["marco-akademia"];
            var arrived = streamer.Update(poi.Position);
            Assert.True(streamer.IsPoiActive(poi.Id));
            Assert.True(arrived.ActivatedPois.Contains(poi.Id) || first.ActivatedPois.Contains(poi.Id));
            streamer.Update(poi.Position + Vector3.UnitX * 20);
            Assert.True(streamer.IsPoiActive(poi.Id));
            var outside = new Vector3(region.Bounds.MinX - 50, center.Y, center.Z);
            streamer.Update(outside);
            Assert.True(streamer.IsLoaded(region.Id));
            Assert.Contains(region.Id, streamer.Update(outside - Vector3.UnitX * 11).Unloaded);
            Assert.False(streamer.IsPoiActive(poi.Id));
            Assert.Null(streamer.Update(new Vector3(100000, 0, 100000)).ActiveRegion);
            Assert.Throws<ArgumentOutOfRangeException>(() => new WorldAreaStreamer(Data, 100, 50));
        }

        [Fact]
        public void ClockWrapsAndBlendsBetweenRegionsWithoutAJump()
        {
            var clock = new WorldClimateClock(Data, 23, 1, 4);
            Assert.Equal(WorldPhase.Night, clock.Phase);
            clock.Advance(7.45f);
            Assert.Equal(6.45f, clock.Hour, 2);
            Assert.Equal(WorldPhase.Dawn, clock.Phase);
            clock.Advance(5.55f);
            Assert.Equal(WorldPhase.Day, clock.Phase);
            Assert.Throws<ArgumentOutOfRangeException>(() => clock.Advance(float.NaN));

            var steady = new WorldClimateClock(Data, 12, 0, 4);
            var initial = steady.Atmosphere.FogDensity;
            steady.Advance(0, "domino-city");
            Assert.Equal(initial, steady.Atmosphere.FogDensity);
            steady.Advance(2, "domino-city");
            var midpoint = steady.Atmosphere.FogDensity;
            steady.Advance(2, "domino-city");
            Assert.Equal("submerso", steady.ClimateId);
            Assert.NotEqual(initial, steady.Atmosphere.FogDensity);
            Assert.Equal((steady.Atmosphere.FogDensity + initial) / 2, midpoint, 6);
        }

        [Fact]
        public void UnifiedMapFiltersMissionsTravelAndSecretsAndRevealsTerrain()
        {
            var map = new TacticalMapModel();
            Assert.Empty(map.BuiltVolumes);
            map.Populate(Data);
            Assert.Equal(Data.Regions.Count, map.Regions.Count);
            Assert.Equal(Data.PointsOfInterest.Count + Data.Dungeons.Count, map.Pins.Count);
            Assert.Contains(map.BuiltVolumes, v => v.Kind == "pyramid");
            var center = Data.Regions["akademia"].Center;
            map.SetFocus(center.X, center.Z);
            Assert.Equal(map.Elevation(center.X, center.Z), map.Focus.Y);
            Assert.InRange(Math.Abs(map.Elevation(center.X, center.Z) - map.Elevation(center.X + .01f, center.Z)), 0, .2f);
            Assert.NotEqual(map.Elevation(0, 420), map.Elevation(0, -145));
            map.SetView(-1, 900, -90);
            Assert.Equal(TacticalMapModel.MinZoom, map.Zoom);
            Assert.Equal(TacticalMapModel.MaxPitch, map.Pitch);
            Assert.Equal(270, map.Heading);
            Assert.Throws<ArgumentOutOfRangeException>(() => map.SetView(float.NaN, 0, 0));
            var state = new OpenWorldState();
            Assert.False(map.IsRegionVisible("arvore-de-luz", state));
            var resonance = Data.PointsOfInterest["ressonancia-arvore-de-luz"];
            map.SetTab(MapTab.FastTravel);
            Assert.True(map.TrySelect(resonance.Id, state));
            Assert.True(state.TryActivateDiscovery(resonance));
            Assert.True(map.IsRegionVisible("arvore-de-luz", state));
            Assert.All(map.VisiblePins(), p => Assert.True(TacticalMapModel.IsFastTravel(p.Kind)));
            Assert.Contains(map.VisiblePins(), p => p.Kind == MapPinKind.Inn);
            map.SetTab(MapTab.Secrets);
            Assert.Null(map.SelectedPin);
            Assert.False(map.TrySelect(resonance.Id, state));
            Assert.All(map.VisiblePins(), p => Assert.True(p.Kind == MapPinKind.Secret || p.Kind == MapPinKind.Collectible));
            map.SetTab(MapTab.Missions);
            Assert.All(map.VisiblePins(), p => Assert.Equal(MapPinKind.Quest, p.Kind));
            map.SetTab(MapTab.Dungeons);
            Assert.Equal(5, map.VisiblePins().Count());
        }

        private static WorldDatabase WithPois(string pois) => WorldDataLoader.LoadJson(
            File.ReadAllText(Path.Combine(Directory, "world_regions.json")),
            File.ReadAllText(Path.Combine(Directory, "world_dungeons.json")),
            pois, File.ReadAllText(Path.Combine(Directory, "world_climate.json")));
    }
}
