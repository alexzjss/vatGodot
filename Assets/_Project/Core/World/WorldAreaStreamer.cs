using System;
using System.Collections.Generic;
using System.Linq;
using System.Numerics;

namespace VAT.Core.World
{
    public sealed class WorldStreamDelta
    {
        internal WorldStreamDelta(List<string> loaded, List<string> unloaded, List<string> entered, List<string> exited, WorldRegion activeRegion)
        {
            Loaded = loaded.AsReadOnly(); Unloaded = unloaded.AsReadOnly();
            ActivatedPois = entered.AsReadOnly(); DeactivatedPois = exited.AsReadOnly();
            ActiveRegion = activeRegion;
        }
        public IReadOnlyList<string> Loaded { get; }
        public IReadOnlyList<string> Unloaded { get; }
        public IReadOnlyList<string> ActivatedPois { get; }
        public IReadOnlyList<string> DeactivatedPois { get; }
        public WorldRegion ActiveRegion { get; }
    }

    public sealed class WorldAreaStreamer
    {
        private readonly WorldDatabase world;
        private readonly float loadRadius;
        private readonly float unloadRadius;
        private readonly float poiRadius;
        private readonly WorldRegion[] regions;
        private readonly WorldPoi[] pois;
        private readonly HashSet<string> loaded = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> activePois = new HashSet<string>(StringComparer.Ordinal);

        public WorldAreaStreamer(WorldDatabase world, float loadRadius = 1150, float unloadRadius = 1400, float poiRadius = 90)
        {
            this.world = world ?? throw new ArgumentNullException(nameof(world));
            if (!(loadRadius >= 0 && unloadRadius > loadRadius && !float.IsInfinity(unloadRadius) && poiRadius >= 0 && poiRadius <= loadRadius))
                throw new ArgumentOutOfRangeException(nameof(loadRadius));
            this.loadRadius = loadRadius; this.unloadRadius = unloadRadius; this.poiRadius = poiRadius;
            regions = world.Regions.Values.OrderBy(r => r.Id, StringComparer.Ordinal).ToArray();
            pois = world.PointsOfInterest.Values.OrderBy(p => p.Id, StringComparer.Ordinal).ToArray();
        }

        public bool IsLoaded(string id) => loaded.Contains(id);
        public bool IsPoiActive(string id) => activePois.Contains(id);

        public WorldStreamDelta Update(Vector3 position)
        {
            WorldValidation.Finite(position.X); WorldValidation.Finite(position.Z);
            var added = new List<string>();
            var removed = new List<string>();
            var appeared = new List<string>();
            var disappeared = new List<string>();
            var active = world.FindRegion(position.X, position.Z);
            foreach (var region in regions)
            {
                var distance = region.Bounds.Distance(position.X, position.Z);
                UpdateSet(loaded, region.Id, distance, loadRadius, unloadRadius, added, removed);
            }

            foreach (var poi in pois)
            {
                var dx = poi.Point.X - position.X;
                var dz = poi.Point.Z - position.Z;
                var distance = loaded.Contains(poi.RegionId) ? MathF.Sqrt(dx * dx + dz * dz) : float.PositiveInfinity;
                UpdateSet(activePois, poi.Id, distance, poiRadius, poiRadius + unloadRadius - loadRadius, appeared, disappeared);
            }
            return new WorldStreamDelta(added, removed, appeared, disappeared, active);
        }

        private static void UpdateSet(HashSet<string> set, string id, float distance, float near, float far,
            List<string> entered, List<string> exited)
        {
            if (distance <= near && set.Add(id)) entered.Add(id);
            else if (distance > far && set.Remove(id)) exited.Add(id);
        }
    }
}
