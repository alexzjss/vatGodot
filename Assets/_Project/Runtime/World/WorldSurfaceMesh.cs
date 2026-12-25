using System;
using UnityEngine;
using UnityEngine.Rendering;
using VAT.Core.World;

namespace VAT.Runtime.World
{
    internal static class WorldSurfaceMesh
    {
        public static Mesh Build(WorldDatabase world, float x, float z, float width, float depth, int resolution,
            bool tactical = false)
        {
            var rows = resolution;
            var side = resolution + 1;
            var vertices = new Vector3[side * (rows + 1)];
            var normals = new Vector3[vertices.Length];
            var uv = new Vector2[vertices.Length];
            var indices = new int[resolution * rows * 6];
            var stepX = width / resolution;
            var stepZ = depth / rows;
            float Height(float a, float b)
            {
                var y = world.Elevation(a, b);
                return tactical ? Mathf.Max(WorldDatabase.WaterLevel, y) : y;
            }
            for (var j = 0; j <= rows; j++)
            for (var i = 0; i <= resolution; i++)
            {
                var k = j * side + i;
                var u = i * stepX;
                var v = j * stepZ;
                var sx = x + u;
                var sz = z + v;
                vertices[k] = new Vector3(u, Height(sx, sz), v);
                normals[k] = new Vector3((Height(sx - stepX, sz) - Height(sx + stepX, sz)) / (2 * stepX), 1,
                    (Height(sx, sz - stepZ) - Height(sx, sz + stepZ)) / (2 * stepZ)).normalized;
                uv[k] = tactical ? new Vector2(i / (float)resolution, j / (float)rows) : new Vector2(sx / 12, sz / 12);
                if (i == resolution || j == rows) continue;
                var t = (j * resolution + i) * 6;
                indices[t] = k; indices[t + 1] = k + side; indices[t + 2] = k + 1;
                indices[t + 3] = k + 1; indices[t + 4] = k + side; indices[t + 5] = k + side + 1;
            }
            var mesh = new Mesh { name = tactical ? "Relevo tático" : "Relevo explorável" };
            if (vertices.Length > ushort.MaxValue) mesh.indexFormat = IndexFormat.UInt32;
            mesh.vertices = vertices; mesh.normals = normals; mesh.uv = uv; mesh.triangles = indices;
            if (!tactical) mesh.RecalculateTangents();
            return mesh;
        }

        public static Mesh BuildGrass(WorldDatabase world, int x, int z, int size)
        {
            var vertices = new System.Collections.Generic.List<Vector3>();
            var uv = new System.Collections.Generic.List<Vector2>();
            var triangles = new System.Collections.Generic.List<int>();
            var random = new System.Random(unchecked(x * 73856093 ^ z * 19349663));
            float Next() => (float)random.NextDouble();
            for (var j = 0; j < size * 2; j++)
            for (var i = 0; i < size * 2; i++)
            {
                var a = (i + Next()) * .5f;
                var b = (j + Next()) * .5f;
                var y = world.Elevation(x + a, z + b);
                if (y <= WorldDatabase.WaterLevel + .28f ||
                    Mathf.Abs(y - world.Elevation(x + a + .5f, z + b)) > .36f ||
                    Mathf.Abs(y - world.Elevation(x + a, z + b + .5f)) > .36f) continue;
                var patch = Mathf.PerlinNoise((x + a) * .08f, (z + b) * .08f);
                if (patch < .34f || Next() > patch + .17f) continue;
                var pos = new Vector3(a, y - .06f, b);
                for (var leaf = 0; leaf < 3; leaf++)
                {
                    var turn = Next() * Mathf.PI * 2;
                    var lateral = new Vector3(Mathf.Cos(turn), 0, Mathf.Sin(turn));
                    var width = lateral * (.034f + Next() * .047f);
                    var k = vertices.Count;
                    vertices.Add(pos - width); vertices.Add(pos + width);
                    vertices.Add(pos + Vector3.up * (.22f + Next() * .52f) + Vector3.Cross(Vector3.up, lateral) * .21f);
                    uv.Add(Vector2.zero); uv.Add(Vector2.right); uv.Add(new Vector2(.5f, 1));
                    triangles.Add(k); triangles.Add(k + 1); triangles.Add(k + 2);
                }
            }
            var mesh = new Mesh { name = "Capim em lâminas" };
            mesh.SetVertices(vertices); mesh.SetUVs(0, uv); mesh.SetTriangles(triangles, 0);
            return mesh;
        }
    }
}
