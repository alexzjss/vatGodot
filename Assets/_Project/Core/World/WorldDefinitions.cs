using System;
using System.Collections.Generic;
using System.Linq;
using System.Numerics;
using System.Runtime.Serialization;

namespace VAT.Core.World
{
    public enum WorldPoiKind { Camp, Inn, Signpost, Secret, IronCrow, Landmark, Mission, Waypoint, Resonance, Viewpoint, WindCurrent }
    public enum WorldPhase { Dawn, Day, Dusk, Night }

    [DataContract]
    public sealed class WorldPoint
    {
        [DataMember(Name = "x", IsRequired = true)] public float X { get; private set; }
        [DataMember(Name = "y", IsRequired = true)] public float Y { get; private set; }
        [DataMember(Name = "z", IsRequired = true)] public float Z { get; private set; }
        public Vector3 Position => new Vector3(X, Y, Z);
        internal void Validate() { WorldValidation.Finite(X); WorldValidation.Finite(Y); WorldValidation.Finite(Z); }
    }

    [DataContract]
    public sealed class WorldBounds
    {
        [DataMember(Name = "minX", IsRequired = true)] public float MinX { get; private set; }
        [DataMember(Name = "maxX", IsRequired = true)] public float MaxX { get; private set; }
        [DataMember(Name = "minZ", IsRequired = true)] public float MinZ { get; private set; }
        [DataMember(Name = "maxZ", IsRequired = true)] public float MaxZ { get; private set; }
        public bool Contains(float x, float z) => x >= MinX && x <= MaxX && z >= MinZ && z <= MaxZ;
        public float Distance(float x, float z)
        {
            var dx = Math.Max(0, Math.Max(MinX - x, x - MaxX));
            var dz = Math.Max(0, Math.Max(MinZ - z, z - MaxZ));
            return MathF.Sqrt(dx * dx + dz * dz);
        }
        internal void Validate()
        {
            WorldValidation.Finite(MinX); WorldValidation.Finite(MaxX);
            WorldValidation.Finite(MinZ); WorldValidation.Finite(MaxZ);
            WorldValidation.Check(MinX < MaxX && MinZ < MaxZ, "Invalid world bounds.");
        }
    }

    [DataContract]
    public sealed class WorldTerrainGrid
    {
        [DataMember(Name = "bounds", IsRequired = true)] public WorldBounds Bounds { get; private set; }
        [DataMember(Name = "columns", IsRequired = true)] public int Columns { get; private set; }
        [DataMember(Name = "rows", IsRequired = true)] public int Rows { get; private set; }
        [DataMember(Name = "feather")] public float Feather { get; private set; }
        [DataMember(Name = "heights", IsRequired = true)] private float[] heights { get; set; }

        public float Sample(float x, float z)
        {
            var u = Math.Clamp((x - Bounds.MinX) / (Bounds.MaxX - Bounds.MinX), 0, 1) * (Columns - 1);
            var v = Math.Clamp((z - Bounds.MinZ) / (Bounds.MaxZ - Bounds.MinZ), 0, 1) * (Rows - 1);
            var i = Math.Min((int)u, Columns - 2);
            var j = Math.Min((int)v, Rows - 2);
            var k = j * Columns + i;
            return WorldValidation.Lerp(WorldValidation.Lerp(heights[k], heights[k + 1], u - i),
                WorldValidation.Lerp(heights[k + Columns], heights[k + Columns + 1], u - i), v - j);
        }

        internal float Weight(float x, float z)
        {
            if (!Bounds.Contains(x, z)) return 0;
            if (Feather == 0) return 1;
            var edge = Math.Min(Math.Min(x - Bounds.MinX, Bounds.MaxX - x), Math.Min(z - Bounds.MinZ, Bounds.MaxZ - z));
            var t = Math.Clamp(edge / Feather, 0, 1);
            return t * t * (3 - 2 * t);
        }

        internal void Validate()
        {
            WorldValidation.Check(Bounds != null && heights != null && Columns >= 2 && Rows >= 2 &&
                (long)Columns * Rows == heights.Length, "Invalid elevation grid.");
            Bounds.Validate();
            WorldValidation.Nonnegative(Feather);
            foreach (var value in heights) WorldValidation.Finite(value);
        }
    }

    [DataContract]
    public sealed class WorldRegion
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "name", IsRequired = true)] public string Name { get; private set; }
        [DataMember(Name = "nationId", IsRequired = true)] public string NationId { get; private set; }
        [DataMember(Name = "biome", IsRequired = true)] public string Biome { get; private set; }
        [DataMember(Name = "surface", IsRequired = true)] public string Surface { get; private set; }
        [DataMember(Name = "climateId", IsRequired = true)] public string ClimateId { get; private set; }
        [DataMember(Name = "bounds", IsRequired = true)] public WorldBounds Bounds { get; private set; }
        [DataMember(Name = "center", IsRequired = true)] public WorldPoint Center { get; private set; }
        [DataMember(Name = "radius", IsRequired = true)] public float Radius { get; private set; }
        [DataMember(Name = "priority", IsRequired = true)] public int Priority { get; private set; }
        [DataMember(Name = "footprints")] private WorldPoint[][] footprints { get; set; }
        [DataMember(Name = "volumes")] private WorldVolume[] volumes { get; set; }
        public IReadOnlyList<WorldVolume> Volumes => WorldValidation.View(volumes);

        public bool Contains(float x, float z)
        {
            if (!Bounds.Contains(x, z)) return false;
            if (footprints == null || footprints.Length == 0)
                return Priority == 0 || DistanceFromCenter(x, z) <= Radius;
            foreach (var polygon in footprints)
            {
                bool inside = false;
                for (int i = 0, j = polygon.Length - 1; i < polygon.Length; j = i++)
                {
                    var a = polygon[i];
                    var b = polygon[j];
                    if ((a.Z > z) != (b.Z > z) && x < (b.X - a.X) * (z - a.Z) / (b.Z - a.Z) + a.X)
                        inside = !inside;
                }
                if (inside) return true;
            }
            return false;
        }

        internal float DistanceFromCenter(float x, float z)
        {
            float dx = x - Center.X, dz = z - Center.Z;
            return MathF.Sqrt(dx * dx + dz * dz);
        }

        internal void Validate()
        {
            WorldValidation.Required(Name); WorldValidation.Required(NationId);
            WorldValidation.Required(Biome); WorldValidation.Required(ClimateId); WorldValidation.Required(Surface);
            WorldValidation.Check(Bounds != null && Center != null && Radius > 0 && Priority >= 0, "Invalid region.");
            Bounds.Validate(); Center.Validate(); WorldValidation.Finite(Radius);
            WorldValidation.Check(Bounds.Contains(Center.X, Center.Z), "Region center lies outside its bounds.");
            foreach (var polygon in WorldValidation.View(footprints))
            {
                WorldValidation.Check(polygon != null && polygon.Length >= 3, "Invalid region footprint.");
                foreach (var point in polygon) WorldValidation.Point(point);
            }
            foreach (var volume in Volumes)
            {
                WorldValidation.Check(volume != null, "Null landmark volume.");
                volume.Validate();
            }
        }
    }

    [DataContract]
    public sealed class WorldVolume
    {
        [DataMember(Name = "kind", IsRequired = true)] public string Kind { get; private set; }
        [DataMember(Name = "center", IsRequired = true)] public WorldPoint Center { get; private set; }
        [DataMember(Name = "size", IsRequired = true)] public WorldPoint Size { get; private set; }
        [DataMember(Name = "yaw")] public float Yaw { get; private set; }
        internal void Validate()
        {
            WorldValidation.Check(Kind == "box" || Kind == "pyramid" || Kind == "dome", "Unknown landmark volume.");
            WorldValidation.Point(Center); WorldValidation.Point(Size); WorldValidation.Finite(Yaw);
            WorldValidation.Check(Size.X > 0 && Size.Y > 0 && Size.Z > 0, "Invalid landmark size.");
        }
    }

    [DataContract]
    public sealed class WorldRoad
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "from", IsRequired = true)] public string From { get; private set; }
        [DataMember(Name = "to", IsRequired = true)] public string To { get; private set; }
        [DataMember(Name = "sprintSeconds", IsRequired = true)] public float SprintSeconds { get; private set; }
        [DataMember(Name = "width", IsRequired = true)] public float HalfWidth { get; private set; }
        [DataMember(Name = "points", IsRequired = true)] private WorldPoint[] points { get; set; }
        public IReadOnlyList<WorldPoint> Points => WorldValidation.View(points);
        internal void Validate()
        {
            WorldValidation.Required(From); WorldValidation.Required(To);
            WorldValidation.Finite(SprintSeconds); WorldValidation.Finite(HalfWidth);
            WorldValidation.Check(SprintSeconds > 0 && HalfWidth > 0 && Points.Count >= 2, "Invalid road.");
            foreach (var point in Points) WorldValidation.Point(point);
        }
    }

    [DataContract]
    public sealed class WorldPoi
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "name", IsRequired = true)] public string Name { get; private set; }
        [DataMember(Name = "kind", IsRequired = true)] private string kind { get; set; }
        [DataMember(Name = "regionId", IsRequired = true)] public string RegionId { get; private set; }
        [DataMember(Name = "position", IsRequired = true)] public WorldPoint Point { get; private set; }
        [DataMember(Name = "description", IsRequired = true)] public string Description { get; private set; }
        [DataMember(Name = "interaction")] public string Interaction { get; private set; }
        [DataMember(Name = "requiredHero")] public string RequiredHero { get; private set; }
        [DataMember(Name = "requiredTool")] public string RequiredTool { get; private set; }
        [DataMember(Name = "grantsTool")] public string GrantsTool { get; private set; }
        [DataMember(Name = "nightOnly")] public bool NightOnly { get; private set; }
        [DataMember(Name = "radius")] public float Radius { get; private set; }
        public WorldPoiKind Kind { get; private set; }
        public Vector3 Position => Point.Position;
        internal void Validate()
        {
            WorldValidation.Required(Name); WorldValidation.Required(Description); WorldValidation.Required(RegionId);
            WorldValidation.Point(Point); WorldValidation.Hero(RequiredHero); WorldValidation.Nonnegative(Radius);
            WorldValidation.Check(Enum.TryParse(kind, true, out WorldPoiKind value) &&
                string.Equals(value.ToString(), kind, StringComparison.OrdinalIgnoreCase), "Invalid point of interest kind.");
            Kind = value;
            if (Kind == WorldPoiKind.Secret || Kind == WorldPoiKind.Mission) WorldValidation.Required(Interaction);
        }
    }

    internal static class WorldValidation
    {
        internal static void Check(bool ok, string message)
        {
            if (!ok) throw new SerializationException(message);
        }
        internal static string Required(string value)
        {
            Check(!string.IsNullOrWhiteSpace(value), "Missing world data text.");
            return value;
        }
        internal static void Finite(float value) => Check(!float.IsNaN(value) && !float.IsInfinity(value), "Invalid world number.");
        internal static void Nonnegative(float value) { Finite(value); Check(value >= 0, "Negative world number."); }
        internal static void Point(WorldPoint point) { Check(point != null, "Missing world position."); point.Validate(); }
        internal static void Hero(string value) =>
            Check(value == null || value == "shinkai" || value == "thomas" || value == "mikhail", "Unknown hero.");
        internal static IReadOnlyList<T> View<T>(T[] data) => data == null ? Array.Empty<T>() : Array.AsReadOnly(data);
        internal static IReadOnlyList<T> Items<T>(T[] data) where T : class
        {
            Check(data != null && data.All(item => item != null), "Invalid world data collection.");
            return View(data);
        }
        internal static float Lerp(float a, float b, float t) => a + (b - a) * t;
    }
}
