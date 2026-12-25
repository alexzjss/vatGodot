using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Linq;
using System.Numerics;

namespace VAT.Core.World
{
    public enum MapPinKind { Landmark, Camp, Dungeon, Quest, Collectible, Inn, Signpost, Secret, Waypoint, Resonance, Viewpoint, WindCurrent }
    public enum MapTab { All, Missions, FastTravel, Dungeons, Secrets }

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
        public const float MinZoom = 140;
        public const float MaxZoom = 60000;
        public const float MinPitch = 28;
        public const float MaxPitch = 85;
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
        public MapPin SelectedPin { get; private set; }
        public MapTab Tab { get; private set; }
        public Vector3 Focus { get; private set; }
        public float Zoom { get; private set; } = 1200;
        public float Pitch { get; private set; } = 62;
        public float Heading { get; private set; }
        public WorldDatabase Database { get; private set; }
        public IEnumerable<WorldVolume> BuiltVolumes => Database == null ? Enumerable.Empty<WorldVolume>() :
            Database.Regions.Values.SelectMany(r => r.Volumes);

        public void Populate(WorldDatabase world)
        {
            Database = world ?? throw new ArgumentNullException(nameof(world));
            pins.Clear(); regions.Clear(); ClearActiveQuest(); SelectedPin = null;
            foreach (var region in world.Regions.Values) AddRegion(new MapRegion(region.Id, region.Name, region.Center.Position));
            foreach (var poi in world.PointsOfInterest.Values)
                AddPin(new MapPin(poi.Id, poi.Name, poi.Position, PinKind(poi.Kind), poi.RegionId));
            foreach (var dungeon in world.Dungeons.Values)
                AddPin(new MapPin(dungeon.Id, dungeon.Name, dungeon.Entrance.Position, MapPinKind.Dungeon, dungeon.RegionId));
        }

        public float Elevation(float x, float z) => Database?.Elevation(x, z) ?? 0;
        public void SetFocus(float x, float z) => Focus = new Vector3(x, Elevation(x, z), z);
        public void SetView(float zoom, float pitch, float heading)
        {
            if (!Finite(zoom) || !Finite(pitch) || !Finite(heading)) throw new ArgumentOutOfRangeException(nameof(zoom));
            Zoom = Math.Clamp(zoom, MinZoom, MaxZoom);
            Pitch = Math.Clamp(pitch, MinPitch, MaxPitch);
            Heading = Normalize(heading);
        }

        public void SetTab(MapTab tab)
        {
            if (!Enum.IsDefined(typeof(MapTab), tab)) throw new ArgumentOutOfRangeException(nameof(tab));
            Tab = tab;
            if (SelectedPin != null && !InTab(SelectedPin.Kind)) SelectedPin = null;
        }

        public IEnumerable<MapPin> VisiblePins(OpenWorldState state = null) =>
            pins.Values.Where(p => InTab(p.Kind) && IsRevealed(p, state));

        public bool TrySelect(string pinId, OpenWorldState state = null)
        {
            if (pinId == null || !pins.TryGetValue(pinId, out var pin) || !InTab(pin.Kind) || !IsRevealed(pin, state)) return false;
            SelectedPin = pin;
            return true;
        }

        public bool IsRegionVisible(string id, OpenWorldState state)
        {
            if (state == null || string.IsNullOrEmpty(id)) return true;
            if (state.IsRegionRevealed(id)) return true;
            return Database != null && Database.Regions.TryGetValue(id, out var region) && state.IsRegionRevealed(region.NationId);
        }

        public static bool IsFastTravel(MapPinKind kind) => kind == MapPinKind.Camp || kind == MapPinKind.Inn ||
            kind == MapPinKind.Waypoint || kind == MapPinKind.Resonance;

        private bool IsRevealed(MapPin pin, OpenWorldState state) => state == null || state.IsTravelUnlocked(pin.Id) ||
            pin.Kind == MapPinKind.Resonance || pin.Kind == MapPinKind.Quest ||
            (pin.Kind == MapPinKind.Dungeon ? state.IsDungeonDiscovered(pin.Id) || IsRegionVisible(pin.RegionId, state) :
                IsRegionVisible(pin.RegionId, state));

        private bool InTab(MapPinKind kind)
        {
            switch (Tab)
            {
                case MapTab.Missions: return kind == MapPinKind.Quest;
                case MapTab.FastTravel: return IsFastTravel(kind);
                case MapTab.Dungeons: return kind == MapPinKind.Dungeon;
                case MapTab.Secrets: return kind == MapPinKind.Secret || kind == MapPinKind.Collectible;
                default: return true;
            }
        }

        private static MapPinKind PinKind(WorldPoiKind kind)
        {
            switch (kind)
            {
                case WorldPoiKind.Camp: return MapPinKind.Camp;
                case WorldPoiKind.Inn: return MapPinKind.Inn;
                case WorldPoiKind.Signpost: return MapPinKind.Signpost;
                case WorldPoiKind.Secret: return MapPinKind.Secret;
                case WorldPoiKind.IronCrow: return MapPinKind.Collectible;
                case WorldPoiKind.Mission: return MapPinKind.Quest;
                case WorldPoiKind.Waypoint: return MapPinKind.Waypoint;
                case WorldPoiKind.Resonance: return MapPinKind.Resonance;
                case WorldPoiKind.Viewpoint: return MapPinKind.Viewpoint;
                case WorldPoiKind.WindCurrent: return MapPinKind.WindCurrent;
                default: return MapPinKind.Landmark;
            }
        }

        private static bool Finite(float value) => !float.IsNaN(value) && !float.IsInfinity(value);
        private static float Normalize(float heading) => (heading % 360 + 360) % 360;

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
            if (SelectedPin?.Id == id) SelectedPin = null;
            return true;
        }

        public void UpdatePlayer(Vector3 position, float headingDegrees)
        {
            if (float.IsNaN(headingDegrees) || float.IsInfinity(headingDegrees))
                throw new ArgumentOutOfRangeException(nameof(headingDegrees));
            PlayerPosition = position;
            PlayerHeading = Normalize(headingDegrees);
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
