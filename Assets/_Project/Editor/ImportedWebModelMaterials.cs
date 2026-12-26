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

        public override uint GetVersion() => 1;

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
                    int mode = UsePaint(material, painted, face) ? 1 : 2;
                    usage.TryGetValue(material, out var flags);
                    usage[material] = flags | mode;
                }
                slots.Add((renderer, materials, painted, face));
            }

            var paintedVariants = new Dictionary<Material, Material>();
            foreach (var pair in usage)
            {
                var original = pair.Key;
                if (pair.Value == 3)
                {
                    var variant = new Material(original) { name = original.name + " (vertex colors)" };
                    Configure(variant, shader, true);
                    context.AddObjectToAsset("VAT Vertex Color " + paintedVariants.Count, variant);
                    paintedVariants.Add(original, variant);
                }
                Configure(original, shader, pair.Value == 1);
            }

            foreach (var slot in slots)
            {
                for (int i = 0; i < slot.Materials.Length; i++)
                {
                    var material = slot.Materials[i];
                    if (material != null && paintedVariants.TryGetValue(material, out var variant) &&
                        UsePaint(material, slot.Painted, slot.Face))
                        slot.Materials[i] = variant;
                }
                slot.Renderer.sharedMaterials = slot.Materials;
            }
        }

        private static bool UsePaint(Material material, bool painted, bool face) =>
            painted && !(face && material.mainTexture != null);

        private static void Configure(Material material, Shader shader, bool painted)
        {
            var atlas = material.mainTexture;
            var color = material.color;
            var scale = material.mainTextureScale;
            var offset = material.mainTextureOffset;
            material.shader = shader;
            material.mainTexture = atlas;
            material.mainTextureScale = scale;
            material.mainTextureOffset = offset;
            material.color = painted && atlas == null ? Color.white : color;
            material.SetFloat("_UseVertexColor", painted ? 1 : 0);
        }
    }
}
