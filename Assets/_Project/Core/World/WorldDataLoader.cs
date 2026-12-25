using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.IO;
using System.Linq;
using System.Numerics;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;

namespace VAT.Core.World
{
    public sealed class WorldDatabase
    {
        public const float WaterLevel = 12.6f;
        // Keep the deck and the surrounding vertices of the 4 m terrain mesh clear.
        private const float TunnelTerrainMargin = 6f;
        private const float TunnelTerrainFeather = 8f;
        private readonly WorldRegion[] regionOrder;
        private readonly IReadOnlyList<WorldPoint> tunnelPoints;
        private readonly float tunnelHalfWidth;
        private readonly Vector2 tunnelMin;
        private readonly Vector2 tunnelMax;
        internal WorldDatabase(IReadOnlyDictionary<string, WorldRegion> regions, IReadOnlyDictionary<string, WorldRoad> roads,
            IReadOnlyList<WorldTerrainGrid> terrain, IReadOnlyDictionary<string, WorldDungeon> dungeons,
            IReadOnlyDictionary<string, WorldPoi> pois, IReadOnlyDictionary<string, WorldClimate> climates, IReadOnlyList<WorldTimePhase> phases)
        {
            Regions = regions; Roads = roads; Terrain = terrain; Dungeons = dungeons; PointsOfInterest = pois;
            Climates = climates; Phases = phases;
            regionOrder = regions.Values.OrderByDescending(r => r.Priority).ThenBy(r => r.Id, StringComparer.Ordinal).ToArray();
            if (roads.TryGetValue("domino-glass-tunnel", out var tunnel))
            {
                tunnelPoints = tunnel.Points;
                tunnelHalfWidth = tunnel.HalfWidth;
                var reach = new Vector2(tunnelHalfWidth + TunnelTerrainMargin + TunnelTerrainFeather);
                tunnelMin = new Vector2(tunnelPoints.Min(p => p.X), tunnelPoints.Min(p => p.Z)) - reach;
                tunnelMax = new Vector2(tunnelPoints.Max(p => p.X), tunnelPoints.Max(p => p.Z)) + reach;
            }
        }

        public IReadOnlyDictionary<string, WorldRegion> Regions { get; }
        public IReadOnlyDictionary<string, WorldRoad> Roads { get; }
        public IReadOnlyList<WorldTerrainGrid> Terrain { get; }
        public IReadOnlyDictionary<string, WorldDungeon> Dungeons { get; }
        public IReadOnlyDictionary<string, WorldPoi> PointsOfInterest { get; }
        public IReadOnlyDictionary<string, WorldClimate> Climates { get; }
        public IReadOnlyList<WorldTimePhase> Phases { get; }

        public WorldRegion FindRegion(float x, float z)
        {
            WorldRegion best = null;
            var distance = float.PositiveInfinity;
            foreach (var region in regionOrder)
            {
                if (best != null && region.Priority < best.Priority) break;
                if (!region.Contains(x, z)) continue;
                var d = region.DistanceFromCenter(x, z) / region.Radius;
                if (d >= distance) continue;
                best = region; distance = d;
            }
            return best;
        }

        public float Elevation(float x, float z)
        {
            WorldValidation.Finite(x); WorldValidation.Finite(z);
            var h = Terrain[0].Sample(x, z);
            for (var i = 1; i < Terrain.Count; i++)
            {
                var grid = Terrain[i];
                var w = grid.Weight(x, z);
                if (w > 0) h = WorldValidation.Lerp(h, grid.Sample(x, z), w);
            }
            var inner = tunnelHalfWidth + TunnelTerrainMargin;
            if (!TrySampleTunnel(x, z, inner + TunnelTerrainFeather, out var floor, out var distance)) return h;
            var blend = 1 - Math.Clamp((distance - inner) / TunnelTerrainFeather, 0, 1);
            return WorldValidation.Lerp(h, Math.Min(h, floor - 1.25f), blend * blend * (3 - 2 * blend));
        }

        public float WaterDepth(float x, float z)
        {
            var region = FindRegion(x, z);
            if (region?.ClimateId == "submerso" || TrySampleTunnel(x, z, tunnelHalfWidth, out _, out _)) return 0;
            return Math.Max(0, WaterLevel - Elevation(x, z));
        }

        private bool TrySampleTunnel(float x, float z, float radius, out float floor, out float distance)
        {
            floor = 0;
            distance = 0;
            if (tunnelPoints == null || x < tunnelMin.X || x > tunnelMax.X || z < tunnelMin.Y || z > tunnelMax.Y)
                return false;
            var point = new Vector2(x, z);
            var nearest = radius * radius;
            var found = false;
            for (var i = 1; i < tunnelPoints.Count; i++)
            {
                var a = tunnelPoints[i - 1];
                var b = tunnelPoints[i];
                var start = new Vector2(a.X, a.Z);
                var span = new Vector2(b.X, b.Z) - start;
                var lengthSquared = span.LengthSquared();
                if (lengthSquared == 0) continue;
                var t = Math.Clamp(Vector2.Dot(point - start, span) / lengthSquared, 0, 1);
                var offset = Vector2.DistanceSquared(point, start + span * t);
                if (offset >= nearest) continue;
                nearest = offset;
                floor = WorldValidation.Lerp(a.Y, b.Y, t);
                found = true;
            }
            if (found) distance = MathF.Sqrt(nearest);
            return found;
        }
    }

    public static class WorldDataLoader
    {
        public static WorldDatabase LoadDirectory(string directory) => LoadJson(
            File.ReadAllText(Path.Combine(directory, "world_regions.json")),
            File.ReadAllText(Path.Combine(directory, "world_dungeons.json")),
            File.ReadAllText(Path.Combine(directory, "world_pois.json")),
            File.ReadAllText(Path.Combine(directory, "world_climate.json")));

        public static WorldDatabase LoadJson(string regionsJson, string dungeonsJson, string poisJson, string climateJson)
        {
            var geography = Read<RegionDocument>(regionsJson);
            var calendar = Read<ClimateDocument>(climateJson);
            var climates = Index(calendar.Climates, c => c.Id, c => c.Validate());
            WorldValidation.Check(climates.ContainsKey("default"), "Missing default climate.");
            var phases = WorldValidation.Items(calendar.Phases);
            WorldValidation.Check(phases.Count == 4, "Expected four time phases.");
            for (var i = 0; i < phases.Count; i++)
            {
                phases[i].Validate((WorldPhase)i);
                WorldValidation.Check(i == 0 || phases[i].Hour > phases[i - 1].Hour, "Unordered time phases.");
            }
            var terrains = WorldValidation.Items(geography.Terrain);
            WorldValidation.Check(terrains.Count > 0, "Missing world elevation.");
            foreach (var grid in terrains) grid.Validate();
            WorldValidation.Check(terrains.Skip(1).All(g => g.Feather > 0), "Local terrain needs a transition.");
            var regions = Index(geography.Regions, r => r.Id, r => r.Validate());
            WorldValidation.Check(regions.Count > 0, "Missing world regions.");
            foreach (var region in regions.Values)
                WorldValidation.Check(regions.TryGetValue(region.NationId, out var nation) &&
                    nation.NationId == nation.Id && climates.ContainsKey(region.ClimateId), "Unknown region nation or climate.");
            var roads = Index(geography.Roads, r => r.Id, r => r.Validate());
            var pois = Index(Read<PoiDocument>(poisJson).Pois, p => p.Id, p => p.Validate());
            foreach (var poi in pois.Values)
                WorldValidation.Check(regions.ContainsKey(poi.RegionId), "Unknown POI region.");
            var dungeons = Index(Read<DungeonDocument>(dungeonsJson).Dungeons, d => d.Id, d => d.Validate());
            foreach (var dungeon in dungeons.Values)
                WorldValidation.Check(regions.ContainsKey(dungeon.RegionId) &&
                    (dungeon.RequiredSecret == null || pois.TryGetValue(dungeon.RequiredSecret, out var secret) &&
                        secret.Kind == WorldPoiKind.Secret), "Unknown dungeon region or entrance secret.");
            WorldValidation.Check(!pois.Keys.Any(dungeons.ContainsKey), "Duplicate dungeon/POI map pin ID.");
            return new WorldDatabase(regions, roads, terrains, dungeons, pois, climates, phases);
        }

        internal static IReadOnlyDictionary<string, T> Index<T>(T[] items, Func<T, string> id, Action<T> validate) where T : class
        {
            var map = new Dictionary<string, T>(StringComparer.Ordinal);
            foreach (var item in WorldValidation.Items(items))
            {
                var key = WorldValidation.Required(id(item));
                WorldValidation.Check(!map.ContainsKey(key), "Duplicate world data ID: " + key);
                validate(item);
                map.Add(key, item);
            }
            return new ReadOnlyDictionary<string, T>(map);
        }

        private static T Read<T>(string json) where T : Document
        {
            WorldValidation.Required(json);
            using (var stream = new MemoryStream(Encoding.UTF8.GetBytes(json)))
            {
                var result = (T)new DataContractJsonSerializer(typeof(T)).ReadObject(stream);
                WorldValidation.Check(result != null && result.SchemaVersion == 1, "Unsupported world schema.");
                return result;
            }
        }

        [DataContract]
        private abstract class Document
        {
            [DataMember(Name = "schemaVersion", IsRequired = true)] public int SchemaVersion { get; set; }
        }

        [DataContract]
        private sealed class RegionDocument : Document
        {
            [DataMember(Name = "regions", IsRequired = true)] public WorldRegion[] Regions { get; set; }
            [DataMember(Name = "terrain", IsRequired = true)] public WorldTerrainGrid[] Terrain { get; set; }
            [DataMember(Name = "roads", IsRequired = true)] public WorldRoad[] Roads { get; set; }
        }

        [DataContract]
        private sealed class PoiDocument : Document
        {
            [DataMember(Name = "pois", IsRequired = true)] public WorldPoi[] Pois { get; set; }
        }

        [DataContract]
        private sealed class DungeonDocument : Document
        {
            [DataMember(Name = "dungeons", IsRequired = true)] public WorldDungeon[] Dungeons { get; set; }
        }

        [DataContract]
        private sealed class ClimateDocument : Document
        {
            [DataMember(Name = "phases", IsRequired = true)] public WorldTimePhase[] Phases { get; set; }
            [DataMember(Name = "climates", IsRequired = true)] public WorldClimate[] Climates { get; set; }
        }
    }
}
