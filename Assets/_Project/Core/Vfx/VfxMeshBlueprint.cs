using System;
using System.Collections.Generic;
using System.Numerics;

namespace VAT.Core.Vfx
{
    public sealed class VfxMeshBlueprint
    {
        private VfxMeshBlueprint(Builder mesh)
        {
            Vertices = mesh.Vertices.AsReadOnly();
            Normals = mesh.Normals.AsReadOnly();
            UVs = mesh.UVs.AsReadOnly();
            Triangles = mesh.Triangles.AsReadOnly();
        }

        public IReadOnlyList<Vector3> Vertices { get; }
        public IReadOnlyList<Vector3> Normals { get; }
        public IReadOnlyList<Vector2> UVs { get; }
        public IReadOnlyList<int> Triangles { get; }

        public static VfxMeshBlueprint BuildSlashArcMesh(float radius = 1.5f, float width = 0.45f,
            float arcDegrees = 145f, float lift = 0.25f, int segments = 32)
        {
            Size(radius, nameof(radius));
            Size(width, nameof(width));
            if (width >= radius) throw new ArgumentOutOfRangeException(nameof(width));
            Range(arcDegrees, 1f, 360f, nameof(arcDegrees));
            Range(lift, -radius * 2f, radius * 2f, nameof(lift));
            Count(segments, 4, nameof(segments));
            var mesh = new Builder();
            for (int i = 0; i <= segments; i++)
            {
                float u = i / (float)segments;
                float angle = (u - 0.5f) * arcDegrees * MathF.PI / 180f;
                float bow = MathF.Sin(u * MathF.PI);
                var radial = new Vector3(MathF.Sin(angle), 0f, MathF.Cos(angle));
                for (int side = 0; side < 2; side++)
                {
                    float offset = side - 0.5f;
                    var vertex = radial * (radius + offset * width * (0.35f + 0.65f * bow));
                    vertex.Y = lift * bow + offset * width * 0.28f * MathF.Sin(angle);
                    mesh.Add(vertex, Vector3.Zero, u, side);
                }
                if (i > 0) mesh.Quad((i - 1) * 2, i * 2);
            }
            mesh.SmoothNormals();
            return new VfxMeshBlueprint(mesh);
        }

        public static VfxMeshBlueprint BuildLightningBranchMesh(float length = 4f, float radius = 0.06f,
            int seed = 1, int segments = 16, int branches = 4, int sides = 8)
        {
            Size(length, nameof(length));
            Size(radius, nameof(radius));
            Count(segments, 4, nameof(segments));
            if (branches < 0 || branches >= segments) throw new ArgumentOutOfRangeException(nameof(branches));
            Count(sides, 3, nameof(sides));
            var random = new Jitter(seed);
            var trunk = new Vector3[segments + 1];
            for (int i = 1; i < segments; i++)
                trunk[i] = new Vector3(random.Signed() * length * 0.09f, random.Signed() * length * 0.07f, length * i / segments);
            trunk[segments] = new Vector3(0f, 0f, length);

            var mesh = new Builder();
            mesh.Tube(trunk, sides, u => radius * (1f - 0.8f * u), 0f);
            for (int branch = 0; branch < branches; branch++)
            {
                int knot = (branch + 1) * segments / (branches + 1);
                var start = trunk[knot];
                var direction = Vector3.Normalize(new Vector3((branch % 2 == 0 ? 1f : -1f) * (0.6f + 0.3f * random.Signed()),
                    random.Signed(), 0.4f + 0.22f * random.Signed()));
                float reach = length * (0.16f + 0.055f * random.Signed());
                var path = new Vector3[5];
                path[0] = start;
                for (int i = 1; i < path.Length; i++)
                    path[i] = start + reach * (direction * (i / 4f) + new Vector3(random.Signed(), random.Signed(), 0f) * 0.09f);
                mesh.Tube(path, sides, u => radius * (0.52f - 0.43f * u), 0f);
            }
            return new VfxMeshBlueprint(mesh);
        }

        public static VfxMeshBlueprint BuildBeamMesh(float length = 6f, float radius = 0.45f,
            float turns = 1.5f, int segments = 24, int sides = 24)
        {
            Size(length, nameof(length));
            Size(radius, nameof(radius));
            Range(turns, -8f, 8f, nameof(turns));
            Count(segments, 2, nameof(segments));
            Count(sides, 8, nameof(sides));
            var points = new Vector3[segments + 1];
            for (int i = 0; i <= segments; i++) points[i] = Vector3.UnitZ * (length * i / segments);
            var mesh = new Builder();
            mesh.Tube(points, sides, u => radius * (0.72f + 0.28f * MathF.Sin(u * MathF.PI)), turns);
            mesh.Cap(0, 0f, points[0], sides, false, radius);
            mesh.Cap(segments * (sides + 1), 1f, points[segments], sides, true, radius);
            return new VfxMeshBlueprint(mesh);
        }

        public static VfxMeshBlueprint BuildDomeMesh(float radius = 3f, int rings = 12, int sides = 32,
            bool fullSphere = false)
        {
            Size(radius, nameof(radius));
            Count(rings, 3, nameof(rings));
            Count(sides, 3, nameof(sides));
            var mesh = new Builder();
            int lastRing = fullSphere ? rings - 1 : rings;
            float latSpan = fullSphere ? MathF.PI : MathF.PI * 0.5f;
            for (int i = 1; i <= lastRing; i++)
            {
                float v = i / (float)rings;
                float lat = latSpan * v;
                float height = !fullSphere && i == rings ? 0f : MathF.Cos(lat);
                int row = mesh.Vertices.Count;
                for (int j = 0; j <= sides; j++)
                {
                    float u = j / (float)sides;
                    float angle = j == sides ? 0f : MathF.PI * 2f * u;
                    var normal = new Vector3(MathF.Cos(angle) * MathF.Sin(lat), height, MathF.Sin(angle) * MathF.Sin(lat));
                    mesh.Add(normal * radius, normal, u, v);
                    if (i > 1 && j > 0) mesh.Quad(row + j - sides - 2, row + j - 1);
                }
            }
            int bottom = (lastRing - 1) * (sides + 1);
            for (int j = 0; j < sides; j++)
            {
                float u = (j + 0.5f) / sides;
                int topPole = mesh.Add(Vector3.UnitY * radius, Vector3.UnitY, u, 0f);
                mesh.Triangle(topPole, j + 1, j);
                if (fullSphere)
                {
                    int bottomPole = mesh.Add(-Vector3.UnitY * radius, -Vector3.UnitY, u, 1f);
                    mesh.Triangle(bottomPole, bottom + j, bottom + j + 1);
                }
            }
            return new VfxMeshBlueprint(mesh);
        }

        public static VfxMeshBlueprint BuildCrystalShardMesh(float height = 1.4f, float radius = 0.3f,
            int sides = 5, int seed = 1)
        {
            Size(height, nameof(height));
            Size(radius, nameof(radius));
            Count(sides, 3, nameof(sides));
            var random = new Jitter(seed);
            var ring = new Vector3[sides];
            for (int i = 0; i < sides; i++)
            {
                float angle = MathF.PI * 2f * i / sides;
                ring[i] = new Vector3(MathF.Cos(angle) * radius, height * (0.36f + random.Signed() * 0.14f),
                    MathF.Sin(angle) * radius);
            }

            var mesh = new Builder();
            var tip = new Vector3(random.Signed() * radius * 0.25f, height, random.Signed() * radius * 0.25f);
            for (int i = 0; i < sides; i++)
            {
                var a = ring[i];
                var b = ring[(i + 1) % sides];
                mesh.Facet(a, tip, b, new Vector2(0f, 0.4f), new Vector2(0.5f, 1f), new Vector2(1f, 0.4f));
                mesh.Facet(a, b, Vector3.Zero, new Vector2(0f, 0.4f), new Vector2(1f, 0.4f), new Vector2(0.5f, 0f));
            }
            return new VfxMeshBlueprint(mesh);
        }

        private static void Size(float value, string parameter) => Range(value, 0.001f, 10000f, parameter);

        private static void Range(float value, float min, float max, string parameter)
        {
            if (!(value >= min && value <= max)) throw new ArgumentOutOfRangeException(parameter);
        }

        private static void Count(int value, int min, string parameter)
        {
            if (value < min || value > 128) throw new ArgumentOutOfRangeException(parameter);
        }

        private struct Jitter
        {
            private uint state;

            public Jitter(int seed) => state = seed == 0 ? 0x6D2B79F5u : unchecked((uint)seed);

            public float Signed()
            {
                state ^= state << 13;
                state ^= state >> 17;
                state ^= state << 5;
                return (state >> 8) * (2f / 16777216f) - 1f;
            }
        }

        private sealed class Builder
        {
            public readonly List<Vector3> Vertices = new List<Vector3>();
            public readonly List<Vector3> Normals = new List<Vector3>();
            public readonly List<Vector2> UVs = new List<Vector2>();
            public readonly List<int> Triangles = new List<int>();

            public int Add(Vector3 vertex, Vector3 normal, float u, float v)
            {
                int index = Vertices.Count;
                Vertices.Add(vertex);
                Normals.Add(normal);
                UVs.Add(new Vector2(u, v));
                return index;
            }

            public void Triangle(int a, int b, int c)
            {
                Triangles.Add(a);
                Triangles.Add(b);
                Triangles.Add(c);
            }

            public void Quad(int a, int b)
            {
                Triangle(a, a + 1, b);
                Triangle(a + 1, b + 1, b);
            }

            public void Facet(Vector3 a, Vector3 b, Vector3 c, Vector2 uvA, Vector2 uvB, Vector2 uvC)
            {
                var normal = Vector3.Normalize(Vector3.Cross(b - a, c - a));
                Triangle(Add(a, normal, uvA.X, uvA.Y), Add(b, normal, uvB.X, uvB.Y), Add(c, normal, uvC.X, uvC.Y));
            }

            public void SmoothNormals()
            {
                for (int i = 0; i < Triangles.Count; i += 3)
                {
                    int a = Triangles[i], b = Triangles[i + 1], c = Triangles[i + 2];
                    var normal = Vector3.Cross(Vertices[b] - Vertices[a], Vertices[c] - Vertices[a]);
                    Normals[a] += normal;
                    Normals[b] += normal;
                    Normals[c] += normal;
                }
                for (int i = 0; i < Normals.Count; i++) Normals[i] = Vector3.Normalize(Normals[i]);
            }

            public void Tube(Vector3[] points, int sides, Func<float, float> radiusAt, float turns)
            {
                for (int i = 0; i < points.Length; i++)
                {
                    var tangent = Vector3.Normalize(points[Math.Min(i + 1, points.Length - 1)] - points[Math.Max(0, i - 1)]);
                    var right = Vector3.Normalize(Vector3.Cross(Vector3.UnitY, tangent));
                    var up = Vector3.Cross(tangent, right);
                    float u = i / (float)(points.Length - 1);
                    float radius = radiusAt(u);
                    int row = Vertices.Count;
                    for (int j = 0; j <= sides; j++)
                    {
                        float v = j / (float)sides;
                        float angle = j == sides ? 0f : MathF.PI * 2f * v;
                        float ridge = turns == 0f ? 1f : 1f + 0.14f * MathF.Cos(angle * 3f - u * turns * MathF.PI * 2f);
                        var normal = right * MathF.Cos(angle) + up * MathF.Sin(angle);
                        Add(points[i] + normal * (radius * ridge), normal, u, v);
                        if (i > 0 && j > 0) Quad(row + j - sides - 2, row + j - 1);
                    }
                }
            }

            public void Cap(int ring, float u, Vector3 center, int sides, bool positive, float radius)
            {
                var normal = positive ? Vector3.UnitZ : -Vector3.UnitZ;
                int hub = Add(center, normal, u, 0.5f);
                int first = Vertices.Count;
                for (int j = 0; j < sides; j++)
                {
                    var vertex = Vertices[ring + j];
                    Add(vertex, normal, u, 0.5f + (vertex.Y - center.Y) / (2f * radius));
                }
                for (int j = 0; j < sides; j++)
                {
                    int a = first + j, b = first + (j + 1) % sides;
                    Triangle(hub, positive ? a : b, positive ? b : a);
                }
            }
        }
    }
}
