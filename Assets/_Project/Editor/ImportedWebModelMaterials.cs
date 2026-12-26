using System;
using System.Collections.Generic;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;

namespace VAT.Editor
{
    internal sealed class ImportedWebModelMaterials : AssetPostprocessor
    {
        private const string Models = "Assets/_Project/Art/Models/ImportedFromWeb/";
        private const string ShaderPath = "Assets/_Project/Shaders/VAT_AnimeCelLit.shader";

        public override uint GetVersion() => 2;

        private void OnPostprocessModel(GameObject model)
        {
            if (!assetPath.StartsWith(Models, StringComparison.Ordinal)) return;
            context.DependsOnArtifact(new GUID(AssetDatabase.AssetPathToGUID(ShaderPath)));
            var shader = AssetDatabase.LoadAssetAtPath<Shader>(ShaderPath);
            if (shader == null) return;

            var slots = new List<(Renderer Renderer, Material[] Materials, bool Painted, bool Face)>();
            var usage = new Dictionary<Material, int>();
            foreach (var renderer in model.GetComponentsInChildren<Renderer>(true))
            {
                var mesh = renderer is SkinnedMeshRenderer skinned ? skinned.sharedMesh
                    : renderer.GetComponent<MeshFilter>()?.sharedMesh;
                if (mesh == null) continue;
                var materials = renderer.sharedMaterials;
                bool painted = mesh.HasVertexAttribute(VertexAttribute.Color);
                bool face = renderer.name == "face";
                foreach (var material in materials)
                {
                    if (material == null) continue;
                    var materialPath = AssetDatabase.GetAssetPath(material);
                    if (!string.IsNullOrEmpty(materialPath) && materialPath != assetPath) continue;
                    int mode = face && material.mainTexture != null ? 4 : painted ? 1 : 2;
                    usage.TryGetValue(material, out var flags);
                    usage[material] = flags | mode;
                }
                slots.Add((renderer, materials, painted, face));
            }

            var variants = new Dictionary<(Material Source, int Mode), Material>();
            int variantIndex = 0;
            foreach (var pair in usage)
            {
                var source = pair.Key;
                if (pair.Value == 1 || pair.Value == 2 || pair.Value == 4)
                    Configure(source, shader, pair.Value);
                else
                {
                    for (int mode = 1; mode <= 4; mode *= 2)
                    {
                        if ((pair.Value & mode) == 0) continue;
                        var variant = new Material(source) { name = source.name + " (VAT " + mode + ")" };
                        Configure(variant, shader, mode);
                        context.AddObjectToAsset("VAT Material " + variantIndex++, variant);
                        variants.Add((source, mode), variant);
                    }
                }
            }

            foreach (var slot in slots)
            {
                for (int i = 0; i < slot.Materials.Length; i++)
                {
                    var material = slot.Materials[i];
                    int mode = slot.Face && material != null && material.mainTexture != null ? 4 : slot.Painted ? 1 : 2;
                    if (material != null && variants.TryGetValue((material, mode), out var variant))
                        slot.Materials[i] = variant;
                }
                slot.Renderer.sharedMaterials = slot.Materials;
            }
        }

        private static void Configure(Material material, Shader shader, int mode)
        {
            var atlas = material.mainTexture;
            var color = material.color;
            var scale = material.mainTextureScale;
            var offset = material.mainTextureOffset;
            var renderType = material.GetTag("RenderType", false);
            bool cutout = mode == 4 || renderType == "TransparentCutout" || renderType == "Transparent" ||
                material.IsKeywordEnabled("_ALPHATEST_ON") ||
                (material.HasProperty("_AlphaClip") && material.GetFloat("_AlphaClip") > .5f) ||
                (material.HasProperty("_Surface") && material.GetFloat("_Surface") > .5f);
            float cutoff = material.HasProperty("_Cutoff") ? material.GetFloat("_Cutoff") : .5f;
            material.shader = shader;
            material.mainTexture = atlas;
            material.mainTextureScale = scale;
            material.mainTextureOffset = offset;
            material.color = mode == 4 || (mode == 1 && atlas == null) ? Color.white : color;
            material.SetFloat("_UseVertexColor", mode == 1 ? 1 : 0);
            material.SetFloat("_AlphaClip", cutout ? 1 : 0);
            material.SetFloat("_Cutoff", Mathf.Clamp(cutoff, .01f, 1));
            material.SetOverrideTag("RenderType", cutout ? "TransparentCutout" : "Opaque");
            material.renderQueue = cutout ? (int)RenderQueue.AlphaTest : (int)RenderQueue.Geometry;
        }
    }
}
