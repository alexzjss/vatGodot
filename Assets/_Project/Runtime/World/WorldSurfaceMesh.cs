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
            var side = resolution + 1;
            var vertices = new Vector3[side * side];
            var normals = new Vector3[vertices.Length];
            var uv = new Vector2[vertices.Length];
            var indices = new int[resolution * resolution * 6];
            var stepX = width / resolution;
            var stepZ = depth / resolution;
            float Height(float a, float b)
            {
                var y = world.Elevation(a, b);
                return tactical ? Mathf.Max(WorldDatabase.WaterLevel, y) : y;
            }
            for (var j = 0; j <= resolution; j++)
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
                uv[k] = tactical ? new Vector2(i / (float)resolution, j / (float)resolution) : new Vector2(sx / 12, sz / 12);
                if (i == resolution || j == resolution) continue;
                var t = (j * resolution + i) * 6;
                indices[t] = k; indices[t + 1] = k + side; indices[t + 2] = k + 1;
                indices[t + 3] = k + 1; indices[t + 4] = k + side; indices[t + 5] = k + side + 1;
            }
            var mesh = new Mesh { name = tactical ? "Relevo tático" : "Relevo explorável" };
            if (vertices.Length > ushort.MaxValue) mesh.indexFormat = IndexFormat.UInt32;
            mesh.vertices = vertices; mesh.normals = normals; mesh.uv = uv; mesh.triangles = indices;
            return mesh;
        }
    }
}
