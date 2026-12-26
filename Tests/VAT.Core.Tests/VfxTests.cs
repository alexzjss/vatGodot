using System;
using System.Linq;
using System.Numerics;
using VAT.Core.Vfx;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class VfxTests
    {
        [Fact]
        public void CatalogCoversAllApprovedEffectsWithoutScreenDistortion()
        {
            AssertGroup("combat", VfxId.BasicSlash, VfxId.HeavySlash, VfxId.HitSparks, VfxId.PerfectParry, VfxId.BladeLock);
            AssertGroup("shinkai", VfxId.Raijin, VfxId.Indra, VfxId.LightningCannon, VfxId.Tsukuyomi, VfxId.GoldenForm, VfxId.DemonicForm);
            AssertGroup("mikhail", VfxId.Fuhaku, VfxId.Wakaze, VfxId.Eakatta, VfxId.Kumoze, VfxId.CelestialWalk, VfxId.IceShards, VfxId.SilverLightArmor);
            AssertGroup("thomas", VfxId.Enbu, VfxId.CreationSpear, VfxId.HekirekiIssen, VfxId.Exzeram, VfxId.Disarmare,
                VfxId.Clymutare, VfxId.PoisonAura, VfxId.HumanFurnace);
            AssertGroup("kaiser", VfxId.SolarLight, VfxId.FireLion);
            AssertGroup("kaizer", VfxId.Amaterasu);
            AssertGroup("trio", VfxId.Cataclysm);
            Assert.Equal(Enum.GetValues<VfxId>(), VfxCatalog.All.Select(effect => effect.Id).OrderBy(id => id));
            Assert.Equal(VfxLayer.Ribbon, VfxCatalog.Get(VfxId.BasicSlash).Layers);
            Assert.True(VfxCatalog.Get(VfxId.LightningCannon).Layers.HasFlag(VfxLayer.Beam));
            Assert.True(VfxCatalog.Get(VfxId.Tsukuyomi).Layers.HasFlag(VfxLayer.Dome));
            Assert.True(VfxCatalog.Get(VfxId.PoisonAura).Layers.HasFlag(VfxLayer.Smoke));
            Assert.All(VfxCatalog.All, effect =>
            {
                Assert.False(effect.UsesScreenDistortion);
                Assert.False(string.IsNullOrWhiteSpace(effect.Name));
                Assert.NotEqual((VfxLayer)0, effect.Layers);
                Assert.True(VfxCatalog.TryGet(effect.Id, out var found));
                Assert.Same(effect, found);
                Assert.Same(effect, VfxCatalog.Get(effect.Id));
            });
        }

        [Fact]
        public void CatalogAndToneRejectUndefinedValues()
        {
            var unknown = (VfxId)(-1);
            Assert.False(VfxCatalog.TryGet(unknown, out var effect));
            Assert.Null(effect);
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxCatalog.Get(unknown));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxColorPalette.Resolve(unknown, VfxTonePreset.SemiRealistic));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxColorPalette.Resolve(VfxId.Raijin, (VfxTonePreset)(-1)));
        }

        [Fact]
        public void TonesChangeSaturationContrastGlowAndSmokeWithoutClippingHdr()
        {
            var soft = VfxToneSettings.For(VfxTonePreset.SemiRealistic);
            var vibrant = VfxToneSettings.For(VfxTonePreset.VibrantAnime);
            Assert.True(vibrant.Saturation > soft.Saturation);
            Assert.True(vibrant.Emission > soft.Emission);
            Assert.True(vibrant.Contrast > soft.Contrast);
            Assert.True(vibrant.Smoke < soft.Smoke);
            foreach (var effect in VfxCatalog.All)
            {
                var muted = VfxColorPalette.Resolve(effect.Id, VfxTonePreset.SemiRealistic);
                var bright = VfxColorPalette.Resolve(effect.Id, VfxTonePreset.VibrantAnime);
                AssertColor(muted.Accent);
                AssertColor(muted.Core);
                AssertColor(bright.Accent);
                AssertColor(bright.Core);
                Assert.True(Peak(bright.Core) > Peak(muted.Core));
                Assert.True(Peak(bright.Core) > 1f);
                Assert.InRange(muted.SmokeOpacity, 0f, 1f);
                Assert.InRange(bright.SmokeOpacity, 0f, 1f);
                if (effect.Layers.HasFlag(VfxLayer.Smoke))
                {
                    Assert.True(bright.SmokeOpacity > 0f);
                    Assert.True(muted.SmokeOpacity > bright.SmokeOpacity);
                }
                else
                {
                    Assert.Equal(0f, muted.SmokeOpacity);
                    Assert.Equal(0f, bright.SmokeOpacity);
                }
            }
        }

        [Theory]
        [InlineData("slash")]
        [InlineData("lightning")]
        [InlineData("unbranched")]
        [InlineData("beam")]
        [InlineData("dome")]
        [InlineData("sphere")]
        [InlineData("crystal")]
        public void ProceduralGeometryHasFiniteAttributesAndValidNonDegenerateTriangles(string shape)
        {
            var mesh = BuildMesh(shape);
            Assert.NotEmpty(mesh.Vertices);
            Assert.NotEmpty(mesh.Triangles);
            Assert.Equal(mesh.Vertices.Count, mesh.UVs.Count);
            Assert.Equal(mesh.Vertices.Count, mesh.Normals.Count);
            Assert.Equal(0, mesh.Triangles.Count % 3);
            Assert.All(mesh.Vertices, v => Assert.True(float.IsFinite(v.X) && float.IsFinite(v.Y) && float.IsFinite(v.Z)));
            Assert.All(mesh.Normals, n => Assert.InRange(n.Length(), 0.999f, 1.001f));
            Assert.All(mesh.UVs, uv =>
            {
                Assert.InRange(uv.X, 0f, 1f);
                Assert.InRange(uv.Y, 0f, 1f);
            });
            var used = new bool[mesh.Vertices.Count];
            for (int i = 0; i < mesh.Triangles.Count; i += 3)
            {
                int a = mesh.Triangles[i], b = mesh.Triangles[i + 1], c = mesh.Triangles[i + 2];
                Assert.InRange(a, 0, mesh.Vertices.Count - 1);
                Assert.InRange(b, 0, mesh.Vertices.Count - 1);
                Assert.InRange(c, 0, mesh.Vertices.Count - 1);
                used[a] = used[b] = used[c] = true;
                var face = Vector3.Cross(mesh.Vertices[b] - mesh.Vertices[a], mesh.Vertices[c] - mesh.Vertices[a]);
                Assert.True(face.LengthSquared() > 0f);
                Assert.True(Vector3.Dot(face, mesh.Normals[a] + mesh.Normals[b] + mesh.Normals[c]) > 0f);
            }
            Assert.All(used, indexUsed => Assert.True(indexUsed));
        }

        [Theory]
        [InlineData("slash")]
        [InlineData("lightning")]
        [InlineData("beam")]
        [InlineData("dome")]
        [InlineData("crystal")]
        public void MeshBuffersAreDeterministicAndContainActualVolumeOrCurvature(string shape)
        {
            var first = BuildMesh(shape);
            var second = BuildMesh(shape);
            Assert.Equal(first.Vertices.AsEnumerable(), second.Vertices);
            Assert.Equal(first.Normals.AsEnumerable(), second.Normals);
            Assert.Equal(first.UVs.AsEnumerable(), second.UVs);
            Assert.Equal(first.Triangles.AsEnumerable(), second.Triangles);
            Assert.True(first.Vertices.Max(v => v.X) > first.Vertices.Min(v => v.X));
            Assert.True(first.Vertices.Max(v => v.Y) > first.Vertices.Min(v => v.Y));
            Assert.True(first.Vertices.Max(v => v.Z) > first.Vertices.Min(v => v.Z));
        }

        [Fact]
        public void LightningBranchesAndSeedAffectGeometryWithoutChangingTheTrunk()
        {
            var unbranched = VfxMeshBlueprint.BuildLightningBranchMesh(seed: 5, branches: 0);
            var branched = VfxMeshBlueprint.BuildLightningBranchMesh(seed: 5, branches: 3);
            var otherSeed = VfxMeshBlueprint.BuildLightningBranchMesh(seed: 6, branches: 3);
            Assert.True(branched.Vertices.Count > unbranched.Vertices.Count);
            Assert.Equal(unbranched.Vertices.AsEnumerable(), branched.Vertices.Take(unbranched.Vertices.Count));
            Assert.Equal(branched.Triangles.AsEnumerable(), otherSeed.Triangles);
            Assert.False(branched.Vertices.SequenceEqual(otherSeed.Vertices));
        }

        [Fact]
        public void HelicalBeamAndDomeOptionsChangeTheirActualSurfaces()
        {
            var smooth = VfxMeshBlueprint.BuildBeamMesh(turns: 0f);
            var twisted = VfxMeshBlueprint.BuildBeamMesh();
            Assert.False(smooth.Vertices.SequenceEqual(twisted.Vertices));
            Assert.Equal(0f, twisted.Vertices.Min(v => v.Z));
            Assert.Equal(6f, twisted.Vertices.Max(v => v.Z));
            Assert.Equal(0f, VfxMeshBlueprint.BuildDomeMesh().Vertices.Min(v => v.Y));
            Assert.Equal(-3f, VfxMeshBlueprint.BuildDomeMesh(fullSphere: true).Vertices.Min(v => v.Y));
            var crystal = VfxMeshBlueprint.BuildCrystalShardMesh(seed: 1);
            Assert.False(crystal.Vertices.SequenceEqual(VfxMeshBlueprint.BuildCrystalShardMesh(seed: 2).Vertices));
        }

        [Fact]
        public void GeneratorsRejectInvalidDimensionsAndTessellation()
        {
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildSlashArcMesh(radius: 0f));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildSlashArcMesh(width: 3f));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildSlashArcMesh(arcDegrees: 361f));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildLightningBranchMesh(branches: -1));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildLightningBranchMesh(radius: float.NaN));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildBeamMesh(length: float.PositiveInfinity));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildBeamMesh(sides: 2));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildDomeMesh(rings: 0));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildDomeMesh(sides: 129));
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxMeshBlueprint.BuildCrystalShardMesh(height: -1f));
        }

        private static VfxMeshBlueprint BuildMesh(string shape)
        {
            switch (shape)
            {
                case "slash": return VfxMeshBlueprint.BuildSlashArcMesh();
                case "lightning": return VfxMeshBlueprint.BuildLightningBranchMesh();
                case "unbranched": return VfxMeshBlueprint.BuildLightningBranchMesh(branches: 0);
                case "beam": return VfxMeshBlueprint.BuildBeamMesh();
                case "dome": return VfxMeshBlueprint.BuildDomeMesh();
                case "sphere": return VfxMeshBlueprint.BuildDomeMesh(fullSphere: true);
                case "crystal": return VfxMeshBlueprint.BuildCrystalShardMesh();
                default: throw new ArgumentOutOfRangeException(nameof(shape));
            }
        }

        private static void AssertGroup(string owner, params VfxId[] ids)
            => Assert.Equal(ids, VfxCatalog.All.Where(effect => effect.Owner == owner).Select(effect => effect.Id));

        private static void AssertColor(VfxColor color)
        {
            Assert.True(float.IsFinite(color.R) && color.R >= 0f);
            Assert.True(float.IsFinite(color.G) && color.G >= 0f);
            Assert.True(float.IsFinite(color.B) && color.B >= 0f);
        }

        private static float Peak(VfxColor color) => Math.Max(color.R, Math.Max(color.G, color.B));
    }
}
