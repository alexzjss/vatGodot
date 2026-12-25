using System.Collections.Generic;
using System.Linq;
using System.Runtime.Serialization;

namespace VAT.Core.World
{
    [DataContract]
    public sealed class WorldDungeon
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "name", IsRequired = true)] public string Name { get; private set; }
        [DataMember(Name = "regionId", IsRequired = true)] public string RegionId { get; private set; }
        [DataMember(Name = "entrance", IsRequired = true)] public WorldPoint Entrance { get; private set; }
        [DataMember(Name = "entranceKind", IsRequired = true)] public string EntranceKind { get; private set; }
        [DataMember(Name = "requiredTool")] public string RequiredTool { get; private set; }
        [DataMember(Name = "requiredHero")] public string RequiredHero { get; private set; }
        [DataMember(Name = "requiredSecret")] public string RequiredSecret { get; private set; }
        [DataMember(Name = "excludedHero")] public string ExcludedHero { get; private set; }
        [DataMember(Name = "rooms", IsRequired = true)] private DungeonRoom[] rooms { get; set; }
        [DataMember(Name = "doors", IsRequired = true)] private DungeonDoor[] doors { get; set; }
        [DataMember(Name = "puzzles", IsRequired = true)] private DungeonPuzzle[] puzzles { get; set; }
        public IReadOnlyDictionary<string, DungeonRoom> Rooms { get; private set; }
        public IReadOnlyDictionary<string, DungeonPuzzle> Puzzles { get; private set; }
        public IReadOnlyList<DungeonDoor> Doors => WorldValidation.View(doors);

        internal void Validate()
        {
            WorldValidation.Required(Name); WorldValidation.Required(RegionId); WorldValidation.Required(EntranceKind);
            WorldValidation.Point(Entrance); WorldValidation.Hero(RequiredHero); WorldValidation.Hero(ExcludedHero);
            Rooms = WorldDataLoader.Index(rooms, r => r.Id, r => r.Validate());
            Puzzles = WorldDataLoader.Index(puzzles, p => p.Id, p => p.Validate());
            WorldValidation.Check(Rooms.Count > 0, "Dungeon has no rooms.");
            foreach (var puzzle in Puzzles.Values)
                WorldValidation.Check(Rooms.ContainsKey(puzzle.RoomId), "Unknown puzzle room.");
            foreach (var door in WorldValidation.Items(doors))
            {
                WorldValidation.Point(door.Position); WorldValidation.Nonnegative(door.HalfWidth);
                WorldValidation.Check(door.RoomId != null && Rooms.ContainsKey(door.RoomId) &&
                    door.Needs.Count > 0 && door.Needs.All(id => id != null && Puzzles.ContainsKey(id)), "Invalid dungeon door.");
            }
        }
    }

    [DataContract]
    public sealed class DungeonRoom
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "center", IsRequired = true)] public WorldPoint Center { get; private set; }
        [DataMember(Name = "outline", IsRequired = true)] private WorldPoint[] outline { get; set; }
        [DataMember(Name = "enemies", IsRequired = true)] private string[] enemies { get; set; }
        [DataMember(Name = "boss")] public string Boss { get; private set; }
        public IReadOnlyList<WorldPoint> Outline => WorldValidation.View(outline);
        public IReadOnlyList<string> Enemies => WorldValidation.View(enemies);
        internal void Validate()
        {
            WorldValidation.Point(Center);
            WorldValidation.Check(Outline.Count >= 3 && enemies != null, "Invalid dungeon room.");
            foreach (var point in Outline) WorldValidation.Point(point);
            foreach (var id in Enemies) WorldValidation.Required(id);
            if (Boss != null) WorldValidation.Required(Boss);
        }
    }

    [DataContract]
    public sealed class DungeonDoor
    {
        [DataMember(Name = "roomId", IsRequired = true)] public string RoomId { get; private set; }
        [DataMember(Name = "position", IsRequired = true)] public WorldPoint Position { get; private set; }
        [DataMember(Name = "halfWidth", IsRequired = true)] public float HalfWidth { get; private set; }
        [DataMember(Name = "needs", IsRequired = true)] private string[] needs { get; set; }
        public IReadOnlyList<string> Needs => WorldValidation.View(needs);
    }

    [DataContract]
    public sealed class DungeonPuzzle
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "roomId", IsRequired = true)] public string RoomId { get; private set; }
        [DataMember(Name = "kind", IsRequired = true)] public string Kind { get; private set; }
        [DataMember(Name = "position", IsRequired = true)] public WorldPoint Position { get; private set; }
        [DataMember(Name = "requiredTool")] public string RequiredTool { get; private set; }
        [DataMember(Name = "requiredHero")] public string RequiredHero { get; private set; }
        [DataMember(Name = "grantsTool")] public string GrantsTool { get; private set; }
        [DataMember(Name = "sequence")] private int[] sequence { get; set; }
        public IReadOnlyList<int> Sequence => WorldValidation.View(sequence);
        internal void Validate()
        {
            WorldValidation.Required(RoomId); WorldValidation.Required(Kind);
            WorldValidation.Point(Position); WorldValidation.Hero(RequiredHero);
        }
    }
}
