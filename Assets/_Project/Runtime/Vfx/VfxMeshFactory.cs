using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using VAT.Core.Vfx;

namespace VAT.Runtime.Vfx
{
    internal enum VfxMeshKind { Ribbon, FineRibbon, Lightning, Beam, Dome, Sphere, Crystal, Quad }

    public sealed class VfxMeshFactory : IDisposable
    {
        private readonly Dictionary<(VfxMeshKind, int), Mesh> meshes = new Dictionary<(VfxMeshKind, int), Mesh>();
        private bool disposed;

        internal Mesh Get(VfxMeshKind kind, int variant = 0)
        {
            if (disposed) throw new ObjectDisposedException(nameof(VfxMeshFactory));
            var key = (kind, variant);
            if (meshes.TryGetValue(key, out var mesh)) return mesh;
            switch (kind)
            {
                case VfxMeshKind.Ribbon: mesh = Convert(VfxMeshBlueprint.BuildSlashArcMesh()); break;
                case VfxMeshKind.FineRibbon: mesh = Convert(VfxMeshBlueprint.BuildSlashArcMesh(width: .11f, arcDegrees: 105f)); break;
                case VfxMeshKind.Lightning: mesh = Convert(VfxMeshBlueprint.BuildLightningBranchMesh(seed: variant)); break;
                case VfxMeshKind.Beam: mesh = Convert(VfxMeshBlueprint.BuildBeamMesh()); break;
                case VfxMeshKind.Dome: mesh = Convert(VfxMeshBlueprint.BuildDomeMesh()); break;
                case VfxMeshKind.Sphere: mesh = Convert(VfxMeshBlueprint.BuildDomeMesh(1, 12, 20, true)); break;
                case VfxMeshKind.Crystal: mesh = Convert(VfxMeshBlueprint.BuildCrystalShardMesh(seed: variant)); break;
                case VfxMeshKind.Quad:
                    mesh = CreateMesh(
                        new[] { new Vector3(-.5f, -.5f), new Vector3(.5f, -.5f), new Vector3(.5f, .5f), new Vector3(-.5f, .5f) },
                        new[] { Vector3.forward, Vector3.forward, Vector3.forward, Vector3.forward },
                        new[] { Vector2.zero, Vector2.right, Vector2.one, Vector2.up },
                        new[] { 0, 1, 2, 0, 2, 3 });
                    break;
                default: throw new ArgumentOutOfRangeException(nameof(kind));
            }
            mesh.name = $"VAT VFX {kind} {variant}";
            meshes.Add(key, mesh);
            return mesh;
        }

        public static Mesh Convert(VfxMeshBlueprint blueprint)
        {
            if (blueprint == null) throw new ArgumentNullException(nameof(blueprint));
            var vertices = new Vector3[blueprint.Vertices.Count];
            var normals = new Vector3[vertices.Length];
            var uv = new Vector2[vertices.Length];
            for (int i = 0; i < vertices.Length; i++)
            {
                var v = blueprint.Vertices[i];
                var n = blueprint.Normals[i];
                var t = blueprint.UVs[i];
                vertices[i] = new Vector3(v.X, v.Y, v.Z);
                normals[i] = new Vector3(n.X, n.Y, n.Z);
                uv[i] = new Vector2(t.X, t.Y);
            }
            var triangles = new int[blueprint.Triangles.Count];
            for (int i = 0; i < triangles.Length; i++) triangles[i] = blueprint.Triangles[i];
            return CreateMesh(vertices, normals, uv, triangles);
        }

        private static Mesh CreateMesh(Vector3[] vertices, Vector3[] normals, Vector2[] uv, int[] triangles)
        {
            var mesh = new Mesh();
            if (vertices.Length > ushort.MaxValue) mesh.indexFormat = IndexFormat.UInt32;
            var colors = new Color32[vertices.Length];
            for (int i = 0; i < colors.Length; i++) colors[i] = new Color32(255, 255, 255, 255);
            mesh.vertices = vertices;
            mesh.normals = normals;
            mesh.uv = uv;
            mesh.colors32 = colors;
            mesh.triangles = triangles;
            return mesh;
        }

        public void Dispose()
        {
            if (disposed) return;
            disposed = true;
            foreach (var mesh in meshes.Values) UnityEngine.Object.Destroy(mesh);
            meshes.Clear();
        }
    }
}
