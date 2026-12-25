using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Numerics;

namespace VAT.Core.World
{
    public enum MapPinKind { Landmark, Camp, Dungeon, Quest, Collectible }

    public sealed class MapRegion
    {
        public MapRegion(string id, string name, Vector3 center)
        {
            OpenWorldState.RequireId(id);
            Id = id;
            Name = name ?? throw new ArgumentNullException(nameof(name));
            Center = center;
        }

        public string Id { get; }
        public string Name { get; }
        public Vector3 Center { get; }
    }

    public sealed class MapPin
    {
        public MapPin(string id, string label, Vector3 position, MapPinKind kind, string regionId = null)
        {
            OpenWorldState.RequireId(id);
            Id = id;
            Label = label ?? throw new ArgumentNullException(nameof(label));
            Position = position;
            Kind = kind;
            RegionId = regionId;
        }

        public string Id { get; }
        public string Label { get; }
        public Vector3 Position { get; }
        public MapPinKind Kind { get; }
        public string RegionId { get; }
    }

    public sealed class TacticalMapModel
    {
        private readonly Dictionary<string, MapPin> pins = new Dictionary<string, MapPin>(StringComparer.Ordinal);
        private readonly Dictionary<string, MapRegion> regions = new Dictionary<string, MapRegion>(StringComparer.Ordinal);

        public TacticalMapModel()
        {
            Pins = new ReadOnlyDictionary<string, MapPin>(pins);
            Regions = new ReadOnlyDictionary<string, MapRegion>(regions);
        }

        public IReadOnlyDictionary<string, MapPin> Pins { get; }
        public IReadOnlyDictionary<string, MapRegion> Regions { get; }
        public Vector3 PlayerPosition { get; private set; }
        public float PlayerHeading { get; private set; }
        public MapPin ActiveQuestWaypoint { get; private set; }

        public void AddRegion(MapRegion region)
        {
            if (region == null) throw new ArgumentNullException(nameof(region));
            regions.Add(region.Id, region);
        }

        public void AddPin(MapPin pin)
        {
            if (pin == null) throw new ArgumentNullException(nameof(pin));
            if (pin.RegionId != null && !regions.ContainsKey(pin.RegionId))
                throw new ArgumentException("The pin references an unknown region.", nameof(pin));
            pins.Add(pin.Id, pin);
        }

        public bool RemovePin(string id)
        {
            if (!pins.Remove(id)) return false;
            if (ActiveQuestWaypoint?.Id == id) ClearActiveQuest();
            return true;
        }

        public void UpdatePlayer(Vector3 position, float headingDegrees)
        {
            if (float.IsNaN(headingDegrees) || float.IsInfinity(headingDegrees))
                throw new ArgumentOutOfRangeException(nameof(headingDegrees));
            PlayerPosition = position;
            var heading = headingDegrees % 360f;
            PlayerHeading = heading < 0f ? heading + 360f : heading;
        }

        public bool TrySetActiveQuest(string pinId)
        {
            if (!pins.TryGetValue(pinId, out var pin) || pin.Kind != MapPinKind.Quest) return false;
            ActiveQuestWaypoint = pin;
            return true;
        }

        public void ClearActiveQuest() => ActiveQuestWaypoint = null;
    }
}
