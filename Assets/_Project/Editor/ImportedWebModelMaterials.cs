using System;
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

namespace VAT.Editor
{
    internal sealed class ImportedWebModelMaterials : AssetPostprocessor
    {
        private const string Models = "Assets/_Project/Art/Models/ImportedFromWeb/";
        private const string ShaderPath = "Assets/_Project/Shaders/VAT_AnimeCelLit.shader";

        private enum Surface { Cloth = 0, Skin = 1, Hair = 3, Metal = 4, Emissive = 7, Iris = 9, Leather = 17 }

        public override uint GetVersion() => 5;

        private void OnPostprocessModel(GameObject model)
        {
            if (!assetPath.StartsWith(Models, StringComparison.Ordinal)) return;
            context.DependsOnArtifact(new GUID(AssetDatabase.AssetPathToGUID(ShaderPath)));
            var shader = AssetDatabase.LoadAssetAtPath<Shader>(ShaderPath);
            if (shader == null) return;

            Texture faceAtlas = null;
            if (Path.GetFileName(assetPath) == "model.fbx")
            {
                var atlasPath = assetPath.Substring(0, assetPath.LastIndexOf('/') + 1) + "face.png";
                if (File.Exists(atlasPath))
                {
                    context.DependsOnArtifact(atlasPath);
                    faceAtlas = AssetDatabase.LoadAssetAtPath<Texture2D>(atlasPath);
                }
            }

            bool omega = assetPath.StartsWith(Models + "omega/", StringComparison.Ordinal);
            var slots = new List<(Renderer Renderer, Material[] Materials, Look?[] Looks)>();
            var usage = new Dictionary<Material, HashSet<Look>>();
            foreach (var renderer in model.GetComponentsInChildren<Renderer>(true))
            {
                var mesh = renderer is SkinnedMeshRenderer skinned ? skinned.sharedMesh
                    : renderer.GetComponent<MeshFilter>()?.sharedMesh;
                if (mesh == null) continue;
                var materials = renderer.sharedMaterials;
                var looks = new Look?[materials.Length];
                bool painted = mesh.HasVertexAttribute(VertexAttribute.Color);
                bool hasSurfaceIds = painted && mesh.HasVertexAttribute(VertexAttribute.TexCoord1) &&
                    (renderer.name == "body" || renderer.name == "face" ||
                     renderer.name == "weapon" || renderer.name == "sheath");
                for (int i = 0; i < materials.Length; i++)
                {
                    var material = materials[i];
                    if (material == null) continue;
                    var materialPath = AssetDatabase.GetAssetPath(material);
                    if (!string.IsNullOrEmpty(materialPath) && materialPath != assetPath) continue;
                    bool face = string.Equals(renderer.name, "face", StringComparison.OrdinalIgnoreCase);
                    bool atlas = face && (faceAtlas != null || ReadBaseMap(material).Texture != null);
                    var look = new Look(Classify(renderer.name, material.name), painted && !atlas, face, atlas, hasSurfaceIds);
                    looks[i] = look;
                    if (!usage.TryGetValue(material, out var presets))
                        usage.Add(material, presets = new HashSet<Look>());
                    presets.Add(look);
                }
                slots.Add((renderer, materials, looks));
            }

            var variants = new Dictionary<(Material Source, Look Preset), Material>();
            int variantIndex = 0;
            foreach (var pair in usage)
            {
                var source = pair.Key;
                Look? preferred = null;
                foreach (var look in pair.Value)
                {
                    if (pair.Value.Count == 1)
                    {
                        Configure(source, shader, look, omega, faceAtlas);
                        continue;
                    }
                    var variant = new Material(source) { name = source.name + " (VAT " + look.Kind + ")" };
                    Configure(variant, shader, look, omega, faceAtlas);
                    context.AddObjectToAsset("VAT Material " + variantIndex++, variant);
                    variants.Add((source, look), variant);
                    if (!look.Painted) continue;
                    if (!preferred.HasValue || (look.SurfaceIds && !preferred.Value.SurfaceIds) ||
                        (look.SurfaceIds == preferred.Value.SurfaceIds && look.Kind == Surface.Cloth))
                        preferred = look;
                }
                if (preferred is Look painted) Configure(source, shader, painted, omega, faceAtlas);
            }

            foreach (var slot in slots)
            {
                for (int i = 0; i < slot.Materials.Length; i++)
                {
                    if (slot.Looks[i] is Look look && variants.TryGetValue((slot.Materials[i], look), out var variant))
                        slot.Materials[i] = variant;
                }
                slot.Renderer.sharedMaterials = slot.Materials;
            }
        }

        private static Surface Classify(string renderer, string material)
        {
            var names = (renderer + " " + material).ToLowerInvariant();
            if (names.Contains("emissive") || names.Contains("glow")) return Surface.Emissive;
            if (names.Contains("iris") || names.Contains("eye")) return Surface.Iris;
            if (names.Contains("hair")) return Surface.Hair;
            if (names.Contains("face") || names.Contains("skin")) return Surface.Skin;
            if (names.Contains("weapon") || names.Contains("metal") || names.Contains("blade")) return Surface.Metal;
            if (names.Contains("leather")) return Surface.Leather;
            return Surface.Cloth;
        }

        private readonly struct Look : IEquatable<Look>
        {
            public readonly Surface Kind;
            public readonly bool Painted, Face, Atlas, SurfaceIds;

            public Look(Surface kind, bool painted, bool face, bool atlas, bool surfaceIds)
            {
                Kind = kind;
                Painted = painted;
                Face = face;
                Atlas = atlas;
                SurfaceIds = surfaceIds;
            }

            public bool Equals(Look other) => Kind == other.Kind && Painted == other.Painted &&
                Face == other.Face && Atlas == other.Atlas && SurfaceIds == other.SurfaceIds;
            public override bool Equals(object obj) => obj is Look other && Equals(other);
            public override int GetHashCode() => HashCode.Combine(Kind, Painted, Face, Atlas, SurfaceIds);
        }

        private static (Texture Texture, Vector2 Scale, Vector2 Offset) ReadBaseMap(Material material)
        {
            foreach (var property in new[] { "_BaseMap", "_MainTex" })
                if (material.HasProperty(property) && material.GetTexture(property) is Texture texture)
                    return (texture, material.GetTextureScale(property), material.GetTextureOffset(property));
            return (material.mainTexture, material.mainTextureScale, material.mainTextureOffset);
        }

        private static void Configure(Material material, Shader shader, Look look, bool omega, Texture faceAtlas)
        {
            var (atlas, scale, offset) = ReadBaseMap(material);
            if (look.Face && faceAtlas != null) atlas = faceAtlas;
            var color = material.color;
            var renderType = material.GetTag("RenderType", false);
            bool cutout = look.Atlas || renderType == "TransparentCutout" || renderType == "Transparent" ||
                material.IsKeywordEnabled("_ALPHATEST_ON") ||
                (material.HasProperty("_AlphaClip") && material.GetFloat("_AlphaClip") > .5f) ||
                (material.HasProperty("_Surface") && material.GetFloat("_Surface") > .5f);
            float cutoff = material.HasProperty("_Cutoff") ? material.GetFloat("_Cutoff") : .5f;
            material.shader = shader;
            material.SetTexture("_BaseMap", atlas);
            material.SetTextureScale("_BaseMap", scale);
            material.SetTextureOffset("_BaseMap", offset);
            material.color = look.Atlas || (look.Painted && atlas == null) ? Color.white : color;
            material.SetFloat("_UseVertexColor", look.Painted ? 1 : 0);
            material.SetFloat("_AlphaClip", cutout ? 1 : 0);
            material.SetFloat("_Cutoff", Mathf.Clamp(cutoff, .01f, 1));
            material.SetFloat("_UseSurfaceIds", look.SurfaceIds ? 1 : 0);
            material.SetFloat("_SurfaceStyle", (float)look.Kind);
            material.SetFloat("_FaceMode", look.Face ? 1 : 0);
            material.SetFloat("_HairSpecularEnabled", look.Kind == Surface.Hair || look.SurfaceIds ? 1 : 0);
            material.SetFloat("_EmissionStrength", omega ? 4.2f : look.Kind == Surface.Emissive ? 3.4f : .20f);
            material.SetFloat("_OutlineEnabled", look.Face ? 0 : 1);
            material.SetFloat("_OutlineWidth", look.Kind == Surface.Metal ? .0015f : .0028f);
            material.SetFloat("_OutlineMinDistance", 2f);
            material.SetFloat("_OutlineMaxDistance", 10f);
            material.SetFloat("_OutlineDistanceScale", .12f);
            material.SetOverrideTag("RenderType", cutout ? "TransparentCutout" : "Opaque");
            material.renderQueue = cutout ? (int)RenderQueue.AlphaTest : (int)RenderQueue.Geometry;
        }
    }
}
