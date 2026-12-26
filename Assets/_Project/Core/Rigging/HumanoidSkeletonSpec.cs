using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Numerics;

namespace VAT.Core.Rigging
{
    public sealed class BoneDefinition
    {
        internal BoneDefinition(string name, string parent)
        {
            Name = name;
            Parent = parent;
        }

        public string Name { get; }
        public string Parent { get; }
        /// <summary>Filho cuja posição define a direção anatômica do osso; null nos terminais.</summary>
        public string PrimaryChild { get; internal set; }
    }

    public sealed class ProportionPreset
    {
        internal ProportionPreset(string name, float height, float shoulder, float hip, float girth)
        {
            Name = name;
            Height = height;
            ShoulderHalfWidth = shoulder;
            HipHalfWidth = hip;
            Girth = girth;
        }

        public string Name { get; }
        public float Height { get; }
        /// <summary>Meia largura entre as articulações dos ombros, em fração da altura.</summary>
        public float ShoulderHalfWidth { get; }
        public float HipHalfWidth { get; }
        public float Girth { get; }
    }

    /// <summary>Socket em repouso: +Y é o eixo principal do item (lâmina, topo) e +Z a sua frente (fio).</summary>
    public sealed class SocketDefinition
    {
        internal SocketDefinition(string id, string parent, Vector3 offset, Vector3 up, Vector3 forward)
        {
            Id = id;
            Parent = parent;
            Offset = offset;
            Up = Vector3.Normalize(up);
            Forward = Vector3.Normalize(forward - Up * Vector3.Dot(forward, Up));
        }

        public string Id { get; }
        public string Parent { get; }
        /// <summary>Deslocamento a partir do osso pai, em fração da altura.</summary>
        public Vector3 Offset { get; }
        public Vector3 Up { get; }
        public Vector3 Forward { get; }
    }

    /// <summary>
    /// Esqueleto mestre no espaço do Unity (+X direita, +Y cima, +Z frente), bind em T-pose.
    /// Espelhado por Tools/blender/vat_skeleton_spec.py.
    /// </summary>
    public static class HumanoidSkeletonSpec
    {
        public const string DefaultPreset = "NPC_Standard";

        public static readonly IReadOnlyList<string> Fingers =
            Array.AsReadOnly(new[] { "Thumb", "Index", "Middle", "Ring", "Little" });
        public static readonly IReadOnlyList<string> Phalanges =
            Array.AsReadOnly(new[] { "Proximal", "Intermediate", "Distal" });

        public static readonly IReadOnlyList<ProportionPreset> Presets = Array.AsReadOnly(new[]
        {
            new ProportionPreset("Shinkai", 1.76f, .104f, .049f, .92f),
            new ProportionPreset("Thomas", 1.80f, .112f, .050f, 1.02f),
            new ProportionPreset("Mikhail", 1.83f, .120f, .052f, 1.14f),
            new ProportionPreset("NPC_Standard", 1.75f, .108f, .051f, 1.00f),
            new ProportionPreset("Boss_Tall", 2.05f, .117f, .052f, 1.10f),
        });

        public static readonly IReadOnlyList<BoneDefinition> Bones = BuildBones();

        public static readonly IReadOnlyList<SocketDefinition> Sockets = BuildSockets();

        /// <summary>Ossos que o Avatar Humanoid do Unity exige.</summary>
        public static readonly IReadOnlyList<string> UnityRequiredBones = Array.AsReadOnly(new[]
        {
            "Hips", "Spine", "Head", "UpperArm_L", "UpperArm_R", "LowerArm_L", "LowerArm_R", "Hand_L", "Hand_R",
            "UpperLeg_L", "UpperLeg_R", "LowerLeg_L", "LowerLeg_R", "Foot_L", "Foot_R",
        });

        private static readonly Dictionary<string, BoneDefinition> ByName = Index();
        private static readonly Dictionary<string, string> Aliases = BuildAliases();

        public static BoneDefinition Bone(string name) =>
            ByName.TryGetValue(name, out var bone) ? bone : throw new ArgumentException($"Osso desconhecido: {name}");

        public static bool Contains(string name) => name != null && ByName.ContainsKey(name);

        public static ProportionPreset Preset(string name)
        {
            foreach (var preset in Presets)
                if (preset.Name == name) return preset;
            throw new ArgumentException($"Preset desconhecido: {name}");
        }

        public static SocketDefinition Socket(string id)
        {
            foreach (var socket in Sockets)
                if (socket.Id == id) return socket;
            throw new ArgumentException($"Socket desconhecido: {id}");
        }

        /// <summary>"Hand_L" ↔ "Hand_R"; ossos centrais não mudam.</summary>
        public static string Mirror(string name)
        {
            if (name.EndsWith("_L", StringComparison.Ordinal)) return name.Substring(0, name.Length - 1) + "R";
            if (name.EndsWith("_R", StringComparison.Ordinal)) return name.Substring(0, name.Length - 1) + "L";
            return name;
        }

        /// <summary>Converte nomes canônicos, do Mixamo e dos FBXs antigos do VAT; null se não reconhecer.</summary>
        public static string ResolveBoneName(string name)
        {
            if (string.IsNullOrEmpty(name)) return null;
            var colon = name.LastIndexOf(':');
            if (colon >= 0) name = name.Substring(colon + 1);
            if (ByName.ContainsKey(name)) return name;
            return Aliases.TryGetValue(name, out var canonical) ? canonical : null;
        }

        /// <summary>Nome em HumanTrait.BoneName do Unity; null para ossos fora do Avatar (raiz e torções).</summary>
        public static string UnityHumanName(string bone)
        {
            if (bone == "Root" || bone.Contains("Twist") || !Contains(bone)) return null;
            var split = bone.Split('_');
            if (split.Length == 1) return bone;
            var side = split[1] == "L" ? "Left" : "Right";
            foreach (var finger in Fingers)
                foreach (var phalanx in Phalanges)
                    if (split[0] == finger + phalanx) return $"{side} {finger} {phalanx}";
            return side + split[0];
        }

        /// <summary>Posição de repouso de cada articulação, em metros.</summary>
        public static IReadOnlyDictionary<string, Vector3> JointPositions(ProportionPreset preset)
        {
            var height = preset.Height;
            Vector3 H(float x, float y, float z) => new Vector3(x, y, z) * height;
            var p = new Dictionary<string, Vector3>
            {
                ["Root"] = Vector3.Zero, ["Hips"] = H(0, .545f, 0), ["Spine"] = H(0, .590f, 0),
                ["Chest"] = H(0, .655f, -.004f), ["UpperChest"] = H(0, .725f, -.006f),
                ["Neck"] = H(0, .825f, -.004f), ["Head"] = H(0, .875f, .002f), ["Jaw"] = H(0, .895f, .012f),
            };
            foreach (var (side, sign) in new[] { ("L", -1f), ("R", 1f) })
            {
                p["Eye_" + side] = H(sign * .019f, .936f, .044f);
                p["Shoulder_" + side] = H(sign * .012f, .815f, .006f);
                var upper = H(sign * preset.ShoulderHalfWidth, .818f, -.004f);
                var elbow = upper + H(sign * .170f, 0, -.004f);
                var wrist = elbow + H(sign * .145f, 0, .004f);
                p["UpperArm_" + side] = upper;
                p["LowerArm_" + side] = elbow;
                p["Hand_" + side] = wrist;
                p["UpperArmTwist_" + side] = (upper + elbow) * .5f;
                p["LowerArmTwist_" + side] = (elbow + wrist) * .5f;
                Finger("Index", .046f, .012f, .024f, .015f);
                Finger("Middle", .046f, .004f, .026f, .017f);
                Finger("Ring", .044f, -.004f, .024f, .016f);
                Finger("Little", .041f, -.012f, .019f, .012f);

                void Finger(string finger, float palm, float front, float proximal, float intermediate)
                {
                    var point = wrist + H(sign * palm, 0, front);
                    p[finger + "Proximal_" + side] = point;
                    point += H(sign * proximal, 0, 0);
                    p[finger + "Intermediate_" + side] = point;
                    p[finger + "Distal_" + side] = point + H(sign * intermediate, 0, 0);
                }

                var direction = Vector3.Normalize(new Vector3(sign * .70f, -.20f, .69f));
                var thumb = wrist + H(sign * .012f, -.006f, .012f);
                p["ThumbProximal_" + side] = thumb;
                thumb += direction * (.024f * height);
                p["ThumbIntermediate_" + side] = thumb;
                p["ThumbDistal_" + side] = thumb + direction * (.019f * height);

                p["UpperLeg_" + side] = H(sign * preset.HipHalfWidth, .527f, 0);
                p["LowerLeg_" + side] = H(sign * preset.HipHalfWidth, .285f, .005f);
                p["Foot_" + side] = H(sign * preset.HipHalfWidth, .045f, -.004f);
                p["Toes_" + side] = H(sign * preset.HipHalfWidth, .014f, .082f);
            }
            return new ReadOnlyDictionary<string, Vector3>(p);
        }

        public static Vector3 SocketPosition(ProportionPreset preset, SocketDefinition socket) =>
            JointPositions(preset)[socket.Parent] + socket.Offset * preset.Height;

        private static IReadOnlyList<BoneDefinition> BuildBones()
        {
            var bones = new List<BoneDefinition>();
            void Add(string name, string parent) => bones.Add(new BoneDefinition(name, parent));
            Add("Root", null);
            Add("Hips", "Root");
            Add("Spine", "Hips");
            Add("Chest", "Spine");
            Add("UpperChest", "Chest");
            Add("Neck", "UpperChest");
            Add("Head", "Neck");
            Add("Jaw", "Head");
            Add("Eye_L", "Head");
            Add("Eye_R", "Head");
            foreach (var s in new[] { "L", "R" })
            {
                Add("Shoulder_" + s, "UpperChest");
                Add("UpperArm_" + s, "Shoulder_" + s);
                Add("UpperArmTwist_" + s, "UpperArm_" + s);
                Add("LowerArm_" + s, "UpperArm_" + s);
                Add("LowerArmTwist_" + s, "LowerArm_" + s);
                Add("Hand_" + s, "LowerArm_" + s);
                foreach (var finger in Fingers)
                {
                    var parent = "Hand_" + s;
                    foreach (var phalanx in Phalanges)
                    {
                        Add($"{finger}{phalanx}_{s}", parent);
                        parent = $"{finger}{phalanx}_{s}";
                    }
                }
                Add("UpperLeg_" + s, "Hips");
                Add("LowerLeg_" + s, "UpperLeg_" + s);
                Add("Foot_" + s, "LowerLeg_" + s);
                Add("Toes_" + s, "Foot_" + s);
            }

            var central = new[] { "Root", "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head" };
            var limbs = new[]
            {
                ("Shoulder", "UpperArm"), ("UpperArm", "LowerArm"), ("LowerArm", "Hand"), ("Hand", "MiddleProximal"),
                ("UpperLeg", "LowerLeg"), ("LowerLeg", "Foot"), ("Foot", "Toes"),
            };
            foreach (var bone in bones)
            {
                var index = Array.IndexOf(central, bone.Name);
                if (index >= 0)
                {
                    if (index + 1 < central.Length) bone.PrimaryChild = central[index + 1];
                    continue;
                }
                var split = bone.Name.Split('_');
                if (split.Length < 2) continue;
                foreach (var (from, to) in limbs)
                    if (split[0] == from) bone.PrimaryChild = $"{to}_{split[1]}";
                foreach (var finger in Fingers)
                    for (var i = 0; i + 1 < Phalanges.Count; i++)
                        if (split[0] == finger + Phalanges[i])
                            bone.PrimaryChild = $"{finger}{Phalanges[i + 1]}_{split[1]}";
            }
            return bones.AsReadOnly();
        }

        private static IReadOnlyList<SocketDefinition> BuildSockets()
        {
            var up = Vector3.UnitY;
            var forward = Vector3.UnitZ;
            var hip = Vector3.Normalize(new Vector3(-.12f, -.45f, -.88f));
            var back = Vector3.Normalize(new Vector3(-.50f, -.866f, 0));
            SocketDefinition S(string id, string parent, float x, float y, float z, Vector3 u, Vector3 f) =>
                new SocketDefinition(id, parent, new Vector3(x, y, z), u, f);
            return Array.AsReadOnly(new[]
            {
                S("Socket_Weapon_R", "Hand_R", .027f, -.012f, 0, forward, Vector3.UnitX),
                S("Socket_Weapon_L", "Hand_L", -.027f, -.012f, 0, forward, -Vector3.UnitX),
                S("Socket_Sheath_Hip_L", "Hips", -.086f, .040f, .040f, hip, up),
                S("Socket_Sheath_Back", "UpperChest", .070f, .060f, -.085f, back, new Vector3(-1, 1, 0)),
                S("Socket_Head_Accessory", "Head", 0, .125f, 0, up, forward),
                S("Socket_Cape_Collar", "UpperChest", 0, .095f, -.052f, up, forward),
                S("Socket_Belt_Left", "Hips", -.094f, .050f, 0, up, forward),
                S("Socket_Belt_Right", "Hips", .094f, .050f, 0, up, forward),
                S("Socket_VFX_Chest", "UpperChest", 0, .015f, .085f, up, forward),
                S("Socket_VFX_Feet", "Root", 0, 0, 0, up, forward),
            });
        }

        private static Dictionary<string, BoneDefinition> Index()
        {
            var map = new Dictionary<string, BoneDefinition>(StringComparer.Ordinal);
            foreach (var bone in Bones) map.Add(bone.Name, bone);
            return map;
        }

        private static Dictionary<string, string> BuildAliases()
        {
            var map = new Dictionary<string, string>(StringComparer.Ordinal)
            {
                ["Spine1"] = "Chest", ["Spine2"] = "UpperChest", ["LeftEye"] = "Eye_L", ["RightEye"] = "Eye_R",
            };
            foreach (var (side, prefix) in new[] { ("L", "Left"), ("R", "Right") })
            {
                foreach (var (mixamo, canonical) in new[]
                {
                    ("Shoulder", "Shoulder"), ("Arm", "UpperArm"), ("ForeArm", "LowerArm"), ("Hand", "Hand"),
                    ("UpLeg", "UpperLeg"), ("Leg", "LowerLeg"), ("Foot", "Foot"), ("ToeBase", "Toes"),
                })
                    map[prefix + mixamo] = $"{canonical}_{side}";
                foreach (var finger in Fingers)
                    for (var i = 0; i < Phalanges.Count; i++)
                        map[$"{prefix}Hand{(finger == "Little" ? "Pinky" : finger)}{i + 1}"] =
                            $"{finger}{Phalanges[i]}_{side}";
                foreach (var legacy in new[] { "Shoulder", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" })
                    map[$"{legacy}.{side}"] = $"{legacy}_{side}";
                map[$"Toe.{side}"] = $"Toes_{side}";
            }
            return map;
        }
    }
}
