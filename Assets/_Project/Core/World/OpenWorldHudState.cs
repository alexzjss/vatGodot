using System;
using System.Collections.Generic;
using System.Linq;
using System.Numerics;

namespace VAT.Core.World
{
    public sealed class OpenWorldHudState
    {
        private static readonly string[] HeroIds = { "shinkai", "thomas", "mikhail" };
        public static IReadOnlyList<string> Party { get; } = Array.AsReadOnly(new[] { "Shinkai", "Thomas", "Mikhail" });
        private readonly TacticalMapModel map;
        private readonly OpenWorldState world;

        public OpenWorldHudState(TacticalMapModel map, OpenWorldState world)
        {
            this.map = map ?? throw new ArgumentNullException(nameof(map));
            this.world = world ?? throw new ArgumentNullException(nameof(world));
        }

        public int ActiveSlot => Array.IndexOf(HeroIds, world.ActiveHeroId) + 1;
        public string QuestLabel => map.ActiveQuestWaypoint?.Label;
        public float? QuestDistance => map.ActiveQuestWaypoint is MapPin quest
            ? Vector3.Distance(map.PlayerPosition, quest.Position) : (float?)null;

        public bool Navigate()
        {
            if (map.ActiveQuestWaypoint != null)
            {
                map.ClearActiveQuest();
                return false;
            }
            var closest = map.Pins.Values.Where(p => p.Kind == MapPinKind.Quest)
                .OrderBy(p => Vector3.DistanceSquared(map.PlayerPosition, p.Position))
                .ThenBy(p => p.Id, StringComparer.Ordinal).FirstOrDefault();
            return closest != null && map.TrySetActiveQuest(closest.Id);
        }

        public IEnumerable<(MapPin Pin, Vector2 Offset)> NearbyPins(float radius)
        {
            if (radius <= 0 || float.IsNaN(radius) || float.IsInfinity(radius))
                throw new ArgumentOutOfRangeException(nameof(radius));
            return map.Pins.Values.Where(p => p.Kind != MapPinKind.Secret && p.Kind != MapPinKind.Collectible)
                .Select(p => (Pin: p, Offset: new Vector2(p.Position.X - map.PlayerPosition.X, p.Position.Z - map.PlayerPosition.Z)))
                .Where(p => p.Offset.LengthSquared() <= radius * radius);
        }
    }
}
