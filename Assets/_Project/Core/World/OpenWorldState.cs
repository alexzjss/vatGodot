using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.World
{
    public enum TravelMode { Trot, Sprint, Horse, Swim, Glide, Climb }

    public sealed class OpenWorldState
    {
        public const float TrotSpeed = 5.5f;
        public const float SprintSpeed = 9f;
        public const float GlideSpeed = 11f;
        public const float ClimbSpeed = 3f;
        public const float MaxStamina = 100f;

        private readonly HashSet<string> regions = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> dungeons = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> camps = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> collectibles = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> waypoints = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> secrets = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> crows = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> revealed = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> tools = new HashSet<string>(new[] { "vento", "raio", "rifle", "teia", "acido", "picareta" }, StringComparer.Ordinal);
        private readonly HashSet<string> clearedDungeons = new HashSet<string>(StringComparer.Ordinal);
        private readonly Dictionary<string, DungeonProgress> progress = new Dictionary<string, DungeonProgress>(StringComparer.Ordinal);

        public TravelMode Mode { get; private set; }
        public bool InDeepWater { get; private set; }
        public bool InCombat { get; private set; }
        public bool CanAttack => !InDeepWater;
        public bool CanBeHit => !InDeepWater;
        public bool CanRideHorse => !InDeepWater && !InCombat;
        public string LastCampId { get; private set; }
        public string ActiveHeroId { get; private set; } = "shinkai";
        public float Stamina { get; private set; } = MaxStamina;
        public bool StaminaExhausted { get; private set; }
        public WorldDungeon ActiveDungeon { get; private set; }
        public string ActiveRoomId { get; private set; }
        public int IronCrowCount => crows.Count;

        public void SetDeepWater(bool value)
        {
            if (InDeepWater == value) return;
            InDeepWater = value;
            Mode = value ? TravelMode.Swim : TravelMode.Trot;
        }

        public void SetInCombat(bool value)
        {
            InCombat = value;
            if (value && (Mode == TravelMode.Horse || Mode == TravelMode.Glide || Mode == TravelMode.Climb)) Mode = TravelMode.Trot;
        }

        public bool TrySetTravelMode(TravelMode mode)
        {
            switch (mode)
            {
                case TravelMode.Trot:
                    if (InDeepWater) return false;
                    break;
                case TravelMode.Sprint:
                    if (InDeepWater || StaminaExhausted) return false;
                    break;
                case TravelMode.Horse:
                    if (!CanRideHorse) return false;
                    break;
                case TravelMode.Swim:
                    if (!InDeepWater) return false;
                    break;
                case TravelMode.Glide:
                case TravelMode.Climb:
                    if (InDeepWater || InCombat || StaminaExhausted) return false;
                    break;
                default:
                    throw new ArgumentOutOfRangeException(nameof(mode));
            }
            Mode = mode;
            return true;
        }

        public bool TryRestAtCamp(string id)
        {
            RequireId(id);
            if (!CanRest) return false;
            camps.Add(id);
            LastCampId = id;
            Mode = TravelMode.Trot;
            Stamina = MaxStamina;
            StaminaExhausted = false;
            return true;
        }

        public bool TryFastTravel(string campId)
        {
            RequireId(campId);
            if (!CanRest || !IsTravelUnlocked(campId)) return false;
            if (camps.Contains(campId)) return TryRestAtCamp(campId);
            Mode = TravelMode.Trot;
            return true;
        }

        private bool CanRest => !InCombat && !InDeepWater && ActiveDungeon == null;
        public bool IsTravelUnlocked(string id) => camps.Contains(id) || waypoints.Contains(id);
        public bool IsRegionRevealed(string id) => revealed.Contains(id);
        public bool HasTool(string id) => tools.Contains(id);
        public bool HasSolvedSecret(string id) => secrets.Contains(id);
        public bool HasCollectedIronCrow(string id) => crows.Contains(id);
        public bool IsDungeonCleared(string id) => clearedDungeons.Contains(id);

        public bool TrySwitchHero(string id)
        {
            if (id != "shinkai" && id != "thomas" && id != "mikhail") return false;
            ActiveHeroId = id;
            return true;
        }

        public bool TryRestAtInn(WorldPoi poi) => poi?.Kind == WorldPoiKind.Inn && TryRestAtCamp(poi.Id);
        public string ReadSignpost(WorldPoi poi) => poi?.Kind == WorldPoiKind.Signpost ? poi.Description : null;

        public bool TryActivateDiscovery(WorldPoi poi)
        {
            if (poi == null || !CanRest) return false;
            switch (poi.Kind)
            {
                case WorldPoiKind.Waypoint: return waypoints.Add(poi.Id);
                case WorldPoiKind.Resonance:
                    revealed.Add(poi.RegionId);
                    return waypoints.Add(poi.Id);
                case WorldPoiKind.Viewpoint:
                    return revealed.Add(poi.RegionId);
                default: return false;
            }
        }

        public bool TrySolveSecret(WorldPoi poi, string interaction, bool isNight)
        {
            if (poi?.Kind != WorldPoiKind.Secret || !CanRest || poi.Interaction != interaction ||
                (poi.NightOnly && !isNight) || !Meets(poi.RequiredHero, poi.RequiredTool) || !secrets.Add(poi.Id)) return false;
            if (poi.GrantsTool != null) tools.Add(poi.GrantsTool);
            return true;
        }

        public bool TryCollectIronCrow(WorldPoi poi, bool isNight) => poi?.Kind == WorldPoiKind.IronCrow &&
            CanRest && (!poi.NightOnly || isNight) && Meets(poi.RequiredHero, poi.RequiredTool) && crows.Add(poi.Id);

        public bool TryEnterDungeon(WorldDungeon dungeon)
        {
            if (dungeon == null || !CanRest || !Meets(dungeon.RequiredHero, dungeon.RequiredTool) ||
                ActiveHeroId == dungeon.ExcludedHero || (dungeon.RequiredSecret != null && !secrets.Contains(dungeon.RequiredSecret))) return false;
            DiscoverDungeon(dungeon.Id);
            if (!progress.ContainsKey(dungeon.Id)) progress.Add(dungeon.Id, new DungeonProgress());
            ActiveDungeon = dungeon;
            ActiveRoomId = null;
            Mode = TravelMode.Trot;
            return true;
        }

        public bool TryEnterDungeonRoom(string id)
        {
            if (ActiveDungeon == null || id == null || !ActiveDungeon.Rooms.ContainsKey(id)) return false;
            var visited = progress[ActiveDungeon.Id];
            if (ActiveDungeon.Doors.Any(d => d.RoomId == id && d.Needs.Any(p => !visited.Puzzles.Contains(p)))) return false;
            ActiveRoomId = id;
            return true;
        }

        public bool TrySolveDungeonPuzzle(string id, IEnumerable<int> sequence = null)
        {
            if (ActiveDungeon == null || id == null || InCombat ||
                !ActiveDungeon.Puzzles.TryGetValue(id, out var puzzle) || puzzle.RoomId != ActiveRoomId ||
                !Meets(puzzle.RequiredHero, puzzle.RequiredTool) ||
                (puzzle.Sequence.Count > 0 && (sequence == null || !puzzle.Sequence.SequenceEqual(sequence)))) return false;
            if (!progress[ActiveDungeon.Id].Puzzles.Add(id)) return false;
            if (puzzle.GrantsTool != null) tools.Add(puzzle.GrantsTool);
            return true;
        }

        public bool TryClearDungeonRoom()
        {
            if (ActiveDungeon == null || ActiveRoomId == null || InCombat) return false;
            var current = progress[ActiveDungeon.Id];
            var room = ActiveDungeon.Rooms[ActiveRoomId];
            current.Enemies.TryGetValue(ActiveRoomId, out var defeated);
            foreach (var required in room.Enemies.Concat(room.Boss == null ? Array.Empty<string>() : new[] { room.Boss }).GroupBy(id => id))
                if (defeated == null || !defeated.TryGetValue(required.Key, out var count) || count < required.Count()) return false;
            if (ActiveDungeon.Puzzles.Values.Any(p => p.RoomId == ActiveRoomId && !current.Puzzles.Contains(p.Id))) return false;
            if (!current.Rooms.Add(ActiveRoomId)) return false;
            if (current.Rooms.Count == ActiveDungeon.Rooms.Count) clearedDungeons.Add(ActiveDungeon.Id);
            return true;
        }

        public bool TryRecordDungeonEnemyDefeat(string enemyId)
        {
            if (ActiveDungeon == null || ActiveRoomId == null || string.IsNullOrEmpty(enemyId)) return false;
            var room = ActiveDungeon.Rooms[ActiveRoomId];
            var needed = room.Enemies.Count(e => e == enemyId) + (room.Boss == enemyId ? 1 : 0);
            if (needed == 0) return false;
            var current = progress[ActiveDungeon.Id];
            if (!current.Enemies.TryGetValue(ActiveRoomId, out var defeated))
            {
                defeated = new Dictionary<string, int>(StringComparer.Ordinal);
                current.Enemies.Add(ActiveRoomId, defeated);
            }
            defeated.TryGetValue(enemyId, out var count);
            if (count >= needed) return false;
            defeated[enemyId] = count + 1;
            return true;
        }

        public bool IsDungeonRoomCleared(string dungeonId, string roomId) =>
            dungeonId != null && progress.TryGetValue(dungeonId, out var current) && current.Rooms.Contains(roomId);

        public bool TryLeaveDungeon()
        {
            if (ActiveDungeon == null || InCombat) return false;
            ActiveDungeon = null;
            ActiveRoomId = null;
            return true;
        }

        public void UpdateStamina(float seconds, bool moving, bool inWindCurrent = false) =>
            UpdateStamina(seconds, moving, inWindCurrent, true);

        public void UpdateStamina(float seconds, bool moving, bool inWindCurrent, bool grounded)
        {
            if (seconds < 0 || float.IsNaN(seconds) || float.IsInfinity(seconds))
                throw new ArgumentOutOfRangeException(nameof(seconds));
            var rate = Mode == TravelMode.Glide ? (inWindCurrent ? 8 : -12) :
                Mode == TravelMode.Climb ? -14 : Mode == TravelMode.Swim ? (moving ? -9 : 0) :
                moving && Mode == TravelMode.Sprint ? -16 : grounded ? 22 : 0;
            Stamina = Math.Clamp(Stamina + seconds * rate, 0, MaxStamina);
            if (Stamina == 0)
            {
                StaminaExhausted = true;
                if (Mode == TravelMode.Sprint || Mode == TravelMode.Glide || Mode == TravelMode.Climb) Mode = TravelMode.Trot;
            }
            else if (Stamina >= 20) StaminaExhausted = false;
        }

        private bool Meets(string hero, string tool) => (hero == null || hero == ActiveHeroId) && (tool == null || tools.Contains(tool));

        private sealed class DungeonProgress
        {
            public readonly HashSet<string> Rooms = new HashSet<string>(StringComparer.Ordinal);
            public readonly HashSet<string> Puzzles = new HashSet<string>(StringComparer.Ordinal);
            public readonly Dictionary<string, Dictionary<string, int>> Enemies = new Dictionary<string, Dictionary<string, int>>(StringComparer.Ordinal);
        }

        public bool DiscoverRegion(string id) => Add(regions, id);
        public bool DiscoverDungeon(string id) => Add(dungeons, id);
        public bool Collect(string id) => Add(collectibles, id);
        public bool IsRegionDiscovered(string id) => regions.Contains(id);
        public bool IsDungeonDiscovered(string id) => dungeons.Contains(id);
        public bool IsCampDiscovered(string id) => camps.Contains(id);
        public bool HasCollected(string id) => collectibles.Contains(id);
        public int CollectibleCount => collectibles.Count;

        private static bool Add(HashSet<string> set, string id)
        {
            RequireId(id);
            return set.Add(id);
        }

        internal static void RequireId(string id)
        {
            if (string.IsNullOrWhiteSpace(id)) throw new ArgumentException("An ID is required.", nameof(id));
        }
    }
}
