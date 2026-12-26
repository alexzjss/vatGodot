using System;
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEngine;
using VAT.Core.Rigging;
using VAT.Runtime.Rigging;

namespace VAT.Editor
{
    public static class VatMasterSkeletonValidator
    {
        private const string ArtFolder = "Assets/_Project/Art";

        /// <summary>Valida os modelos selecionados no Project ou, sem seleção, todos os de Art.</summary>
        [MenuItem("VAT/Validate Character Skeletons")]
        public static void ValidateCharacterSkeletons()
        {
            var paths = Selection.GetFiltered<GameObject>(SelectionMode.Assets)
                .Select(AssetDatabase.GetAssetPath)
                .Where(path => AssetImporter.GetAtPath(path) is ModelImporter)
                .ToList();
            if (paths.Count == 0)
                paths = AssetDatabase.FindAssets("t:Model", new[] { ArtFolder })
                    .Select(AssetDatabase.GUIDToAssetPath)
                    .ToList();

            var characters = 0;
            var failed = 0;
            foreach (var path in paths)
            {
                var model = AssetDatabase.LoadAssetAtPath<GameObject>(path);
                if (model == null) continue;
                var root = model.transform;
                var bones = RigBones.Collect(root);
                // Armas e cenários não têm quadril; rigs e modelos Humanoid precisam ter.
                if (!bones.ContainsKey("Hips") && !IsCharacter(path)) continue;

                characters++;
                var issues = Check(path, root, bones);
                var errors = issues.Count(issue => issue.StartsWith("Erro", StringComparison.Ordinal));
                if (errors > 0) failed++;
                var report = $"{path}: {errors} erro(s), {issues.Count - errors} aviso(s)\n" + string.Join("\n", issues);
                if (errors > 0) Debug.LogError(report, model);
                else if (issues.Count > 0) Debug.LogWarning(report, model);
                else Debug.Log(report, model);
            }
            Debug.Log($"VAT: {characters} personagem(ns) validado(s), {failed} com erro.");
        }

        private static bool IsCharacter(string path) =>
            path.StartsWith(ArtFolder + "/Rigging/", StringComparison.Ordinal) ||
            AssetImporter.GetAtPath(path) is ModelImporter { animationType: ModelImporterAnimationType.Human };

        private static List<string> Check(string path, Transform root, Dictionary<string, Transform> bones)
        {
            var nodes = root.GetComponentsInChildren<Transform>(true)
                .Where(transform => transform != root)
                .Select(transform => new SkeletonNode(transform.name,
                    transform.parent == root ? null : transform.parent.name,
                    RigBones.ToCore(RigBones.RootPosition(root, transform))));
            var issues = SkeletonValidation.Validate(nodes.ToList())
                .Select(issue => (issue.Severity == IssueSeverity.Error ? "Erro: " : "Aviso: ") + issue.Message)
                .ToList();

            var importer = (ModelImporter)AssetImporter.GetAtPath(path);
            var avatar = AssetDatabase.LoadAllAssetsAtPath(path).OfType<Avatar>().FirstOrDefault();
            if (importer.animationType != ModelImporterAnimationType.Human)
                issues.Add("Aviso: o Rig não está configurado como Humanoid.");
            else if (avatar == null || !avatar.isValid || !avatar.isHuman)
                issues.Add("Erro: o Avatar Humanoid é inválido.");

            foreach (var definition in HumanoidSkeletonSpec.Sockets)
            {
                var socket = root.GetComponentsInChildren<Transform>(true)
                    .FirstOrDefault(transform => transform.name == definition.Id);
                if (socket == null) continue;
                var align = SkeletonSocketBinder.SocketAlignment(bones, root, definition);
                var error = SkeletonSocketBinder.AxisError(root, socket, definition, align);
                if (error > 5f) issues.Add($"Erro: {definition.Id} está {error:0}° fora dos eixos canônicos.");
                var scale = socket.lossyScale;
                if (!EquipmentSocketCatalog.IsSafeScale(RigBones.ToCore(scale)))
                    issues.Add($"Aviso: {definition.Id} herda escala {scale}.");
            }
            return issues;
        }
    }
}
