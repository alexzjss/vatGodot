using System;
using System.Collections.Generic;
using System.Numerics;

namespace VAT.Core.Rigging
{
    /// <summary>Transform de um personagem em repouso, no espaço da raiz do modelo.</summary>
    public readonly struct SkeletonNode
    {
        public SkeletonNode(string name, string parent, Vector3 position)
        {
            Name = name;
            Parent = parent;
            Position = position;
        }

        public string Name { get; }
        public string Parent { get; }
        public Vector3 Position { get; }
    }

    public enum IssueSeverity
    {
        Warning,
        Error,
    }

    public sealed class SkeletonIssue
    {
        internal SkeletonIssue(IssueSeverity severity, string message)
        {
            Severity = severity;
            Message = message;
        }

        public IssueSeverity Severity { get; }
        public string Message { get; }
        public override string ToString() => $"{Severity}: {Message}";
    }

    public static class SkeletonValidation
    {
        /// <summary>
        /// Compara um esqueleto importado com o mestre. Erros: falta de ossos do Avatar Humanoid,
        /// hierarquia contraditória, assimetria, duplicatas e NaN. O que só o mestre tem vira aviso.
        /// </summary>
        public static IReadOnlyList<SkeletonIssue> Validate(IReadOnlyList<SkeletonNode> nodes)
        {
            var issues = new List<SkeletonIssue>();
            void Error(string message) => issues.Add(new SkeletonIssue(IssueSeverity.Error, message));
            void Warning(string message) => issues.Add(new SkeletonIssue(IssueSeverity.Warning, message));

            var parents = new Dictionary<string, string>(StringComparer.Ordinal);
            foreach (var node in nodes)
            {
                if (!parents.ContainsKey(node.Name)) parents.Add(node.Name, node.Parent);
                var p = node.Position;
                var sum = p.X + p.Y + p.Z;
                if (float.IsNaN(sum) || float.IsInfinity(sum)) Error($"Posição não finita em {node.Name}");
            }

            var found = new Dictionary<string, SkeletonNode>(StringComparer.Ordinal);
            var sockets = new HashSet<string>(StringComparer.Ordinal);
            foreach (var node in nodes)
            {
                if (node.Name.StartsWith("Socket_", StringComparison.Ordinal))
                {
                    sockets.Add(node.Name);
                    continue;
                }
                var canonical = HumanoidSkeletonSpec.ResolveBoneName(node.Name);
                if (canonical == null) continue;
                if (found.ContainsKey(canonical)) Error($"Osso duplicado: {canonical}");
                else found.Add(canonical, node);
            }

            foreach (var bone in HumanoidSkeletonSpec.Bones)
            {
                if (found.ContainsKey(bone.Name)) continue;
                if (Contains(HumanoidSkeletonSpec.UnityRequiredBones, bone.Name)) Error($"Osso obrigatório ausente: {bone.Name}");
                else Warning($"Osso do mestre ausente: {bone.Name}");
            }

            // O pai esperado é o ancestral canônico mais próximo que o modelo possui.
            foreach (var entry in found)
            {
                var expected = HumanoidSkeletonSpec.Bone(entry.Key).Parent;
                while (expected != null && !found.ContainsKey(expected))
                    expected = HumanoidSkeletonSpec.Bone(expected).Parent;
                if (expected != null && !IsDescendant(parents, entry.Value.Name, found[expected].Name))
                    Error($"Hierarquia: {entry.Key} deveria descender de {expected}");
            }

            var height = 0f;
            if (found.TryGetValue("Head", out var head) && (found.TryGetValue("Foot_L", out var foot) ||
                found.TryGetValue("Foot_R", out foot)))
                height = head.Position.Y - foot.Position.Y;
            if (height <= 0 && found.ContainsKey("Head")) Error("Cabeça abaixo dos pés: eixo Y incorreto");

            var tolerance = Math.Max(height * .01f, .005f);
            var center = found.TryGetValue("Hips", out var hips) ? hips.Position.X : 0;
            foreach (var entry in found)
            {
                if (!entry.Key.EndsWith("_L", StringComparison.Ordinal)) continue;
                if (!found.TryGetValue(HumanoidSkeletonSpec.Mirror(entry.Key), out var other)) continue;
                var left = entry.Value.Position;
                var right = other.Position;
                var mirrored = new Vector3(2 * center - right.X, right.Y, right.Z);
                if (Vector3.Distance(left, mirrored) > tolerance)
                    Error($"Assimetria L/R em {entry.Key}: {Vector3.Distance(left, mirrored):0.000} m");
                if (left.X - center > tolerance) Error($"{entry.Key} está no lado direito (+X)");
            }

            foreach (var socket in HumanoidSkeletonSpec.Sockets)
            {
                if (!sockets.Contains(socket.Id))
                {
                    Warning($"Socket ausente: {socket.Id}");
                    continue;
                }
                if (found.TryGetValue(socket.Parent, out var parent) &&
                    !IsDescendant(parents, socket.Id, parent.Name))
                    Error($"Socket {socket.Id} deveria ser filho de {socket.Parent}");
            }
            return issues;
        }

        private static bool IsDescendant(Dictionary<string, string> parents, string node, string ancestor)
        {
            // O limite de passos evita laços em dados malformados.
            for (var step = 0; step <= parents.Count; step++)
            {
                if (!parents.TryGetValue(node, out node) || node == null) return false;
                if (node == ancestor) return true;
            }
            return false;
        }

        private static bool Contains(IReadOnlyList<string> list, string value)
        {
            foreach (var item in list)
                if (item == value) return true;
            return false;
        }
    }
}
