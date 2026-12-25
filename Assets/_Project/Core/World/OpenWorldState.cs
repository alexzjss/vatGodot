using System;
using System.Collections.Generic;

namespace VAT.Core.World
{
    public enum TravelMode { Trot, Sprint, Horse, Swim }

    public sealed class OpenWorldState
    {
        public const float TrotSpeed = 5.5f;
        public const float SprintSpeed = 9f;

        private readonly HashSet<string> regions = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> dungeons = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> camps = new HashSet<string>(StringComparer.Ordinal);
        private readonly HashSet<string> collectibles = new HashSet<string>(StringComparer.Ordinal);

        public TravelMode Mode { get; private set; }
        public bool InDeepWater { get; private set; }
        public bool InCombat { get; private set; }
        public bool CanAttack => !InDeepWater;
        public bool CanRideHorse => !InDeepWater && !InCombat;
        public string LastCampId { get; private set; }

        public void SetDeepWater(bool value)
        {
            if (InDeepWater == value) return;
            InDeepWater = value;
            Mode = value ? TravelMode.Swim : TravelMode.Trot;
        }

        public void SetInCombat(bool value)
        {
            InCombat = value;
            if (value && Mode == TravelMode.Horse) Mode = TravelMode.Trot;
        }

        public bool TrySetTravelMode(TravelMode mode)
        {
            switch (mode)
            {
                case TravelMode.Trot:
                case TravelMode.Sprint:
                    if (InDeepWater) return false;
                    break;
                case TravelMode.Horse:
                    if (!CanRideHorse) return false;
                    break;
                case TravelMode.Swim:
                    if (!InDeepWater) return false;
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
            if (InCombat || InDeepWater) return false;
            camps.Add(id);
            LastCampId = id;
            Mode = TravelMode.Trot;
            return true;
        }

        public bool TryFastTravel(string campId)
        {
            RequireId(campId);
            return camps.Contains(campId) && TryRestAtCamp(campId);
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
