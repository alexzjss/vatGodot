using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Numerics;
using System.Text.Json;
using VAT.Core.Rigging;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class RiggingTests
    {
        private static readonly JsonElement Manifest = JsonDocument.Parse(
            File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Seed", "master_skeleton.json"))).RootElement;

        private static readonly string[] RequiredSockets =
        {
            "Socket_Weapon_R", "Socket_Weapon_L", "Socket_Sheath_Hip_L", "Socket_Sheath_Back",
            "Socket_Head_Accessory", "Socket_Cape_Collar", "Socket_Belt_Left", "Socket_Belt_Right",
            "Socket_VFX_Chest", "Socket_VFX_Feet",
        };

        public static IEnumerable<object[]> PresetNames => HumanoidSkeletonSpec.Presets.Select(p => new object[] { p.Name });

        [Fact]
        public void HierarchyHasEveryMasterBoneOnceAndASingleRoot()
        {
            var bones = HumanoidSkeletonSpec.Bones;
            Assert.Equal(60, bones.Count);
            Assert.Equal(bones.Count, bones.Select(b => b.Name).Distinct().Count());
            Assert.Equal("Root", bones.Single(b => b.Parent == null).Name);
            var seen = new HashSet<string>();
            foreach (var bone in bones)
            {
                if (bone.Parent != null) Assert.Contains(bone.Parent, seen);
                seen.Add(bone.Name);
            }
            foreach (var side in new[] { "L", "R" })
            {
                foreach (var finger in HumanoidSkeletonSpec.Fingers)
                {
                    Assert.Equal("Hand_" + side, HumanoidSkeletonSpec.Bone($"{finger}Proximal_{side}").Parent);
                    Assert.Equal($"{finger}Intermediate_{side}", HumanoidSkeletonSpec.Bone($"{finger}Distal_{side}").Parent);
                }
                Assert.Equal("LowerArm_" + side, HumanoidSkeletonSpec.Bone("Hand_" + side).Parent);
                Assert.Equal("UpperArm_" + side, HumanoidSkeletonSpec.Bone("UpperArmTwist_" + side).Parent);
                Assert.Equal("Foot_" + side, HumanoidSkeletonSpec.Bone("Toes_" + side).Parent);
            }
        }

        [Fact]
        public void SpecMatchesTheBlenderManifest()
        {
            var bones = Manifest.GetProperty("bones").EnumerateArray().ToList();
            Assert.Equal(HumanoidSkeletonSpec.Bones.Select(b => (b.Name, b.Parent, b.PrimaryChild)),
                bones.Select(b => (Text(b, "name"), Text(b, "parent"), Text(b, "primaryChild"))));
            foreach (var bone in bones)
            {
                var name = Text(bone, "name");
                var limited = bone.TryGetProperty("limits", out var limits);
                Assert.Equal(limited, AnatomicalJointLimits.TryGet(name, out var limit));
                if (!limited) continue;
                var ranges = new[] { limit.Pitch, limit.Yaw, limit.Roll };
                for (var i = 0; i < 3; i++)
                {
                    Assert.Equal(limits[i][0].GetSingle(), ranges[i].Min);
                    Assert.Equal(limits[i][1].GetSingle(), ranges[i].Max);
                }
                var frame = AnatomicalJointLimits.Frame(name);
                var axes = bone.GetProperty("axes");
                Close(Vector(axes[0]), frame.PitchAxis);
                Close(Vector(axes[1]), frame.YawAxis);
                Close(Vector(axes[2]), frame.RollAxis);
                Close(Vector(bone.GetProperty("direction")), frame.Direction);
            }
        }

        [Theory]
        [MemberData(nameof(PresetNames))]
        public void ProportionsAndSocketsMatchTheManifest(string name)
        {
            var preset = HumanoidSkeletonSpec.Preset(name);
            var expected = Manifest.GetProperty("presets").GetProperty(name);
            Assert.Equal(expected.GetProperty("height").GetSingle(), preset.Height);
            var joints = HumanoidSkeletonSpec.JointPositions(preset);
            Assert.Equal(HumanoidSkeletonSpec.Bones.Count, joints.Count);
            foreach (var joint in joints)
                Close(Vector(expected.GetProperty("joints").GetProperty(joint.Key)), joint.Value, 2e-4f);
            foreach (var socket in HumanoidSkeletonSpec.Sockets)
                Close(Vector(expected.GetProperty("sockets").GetProperty(socket.Id)),
                    HumanoidSkeletonSpec.SocketPosition(preset, socket), 2e-4f);
        }

        [Theory]
        [MemberData(nameof(PresetNames))]
        public void LeftAndRightAreMirroredAndProportionsStayHuman(string name)
        {
            var preset = HumanoidSkeletonSpec.Preset(name);
            var joints = HumanoidSkeletonSpec.JointPositions(preset);
            foreach (var bone in HumanoidSkeletonSpec.Bones.Where(b => b.Name.EndsWith("_L", StringComparison.Ordinal)))
            {
                var left = joints[bone.Name];
                var right = joints[HumanoidSkeletonSpec.Mirror(bone.Name)];
                Close(new Vector3(-left.X, left.Y, left.Z), right);
                Assert.True(left.X < 0, bone.Name);
            }
            var arm = Vector3.Distance(joints["UpperArm_L"], joints["LowerArm_L"]);
            var forearm = Vector3.Distance(joints["LowerArm_L"], joints["Hand_L"]);
            var thigh = Vector3.Distance(joints["UpperLeg_L"], joints["LowerLeg_L"]);
            var shin = Vector3.Distance(joints["LowerLeg_L"], joints["Foot_L"]);
            var span = 2 * Math.Abs(joints["MiddleDistal_L"].X - .012f * preset.Height);
            Assert.InRange(arm / forearm, 1f, 1.3f);
            Assert.InRange(thigh / shin, .95f, 1.1f);
            Assert.InRange(span / preset.Height, .93f, 1.08f);
            Assert.InRange(preset.Height - joints["Head"].Y, .1f * preset.Height, .14f * preset.Height);
        }

        [Fact]
        public void PresetsHaveTheRequestedHeights()
        {
            Assert.Equal(new[] { ("Shinkai", 1.76f), ("Thomas", 1.80f), ("Mikhail", 1.83f), ("NPC_Standard", 1.75f), ("Boss_Tall", 2.05f) },
                HumanoidSkeletonSpec.Presets.Select(p => (p.Name, p.Height)));
            Assert.Throws<ArgumentException>(() => HumanoidSkeletonSpec.Preset("Gigante"));
        }

        [Fact]
        public void ElbowsAndKneesAreHingesThatNeverHyperextend()
        {
            foreach (var bone in new[] { "LowerArm_L", "LowerArm_R", "LowerLeg_L", "LowerLeg_R" })
            {
                var limit = AnatomicalJointLimits.Limit(bone);
                Assert.Equal(0, limit.Pitch.Min);
                Assert.Equal(0, limit.Yaw.Min);
                Assert.Equal(0, limit.Yaw.Max);
                var clamped = limit.Clamp(new JointAngles(-30, 25, 0));
                Assert.Equal(0, clamped.Pitch);
                Assert.Equal(0, clamped.Yaw);
            }
            Assert.Equal(0, AnatomicalJointLimits.Limit("LowerLeg_L").Roll.Max);
        }

        [Theory]
        [InlineData("L", -1f)]
        [InlineData("R", 1f)]
        public void PositiveFlexionBendsElbowForwardAndKneeBackward(string side, float sign)
        {
            var forearm = Vector3.Transform(new Vector3(sign, 0, 0),
                AnatomicalJointLimits.Compose("LowerArm_" + side, new JointAngles(90, 0, 0)));
            Close(Vector3.UnitZ, forearm);
            var shin = Vector3.Transform(-Vector3.UnitY,
                AnatomicalJointLimits.Compose("LowerLeg_" + side, new JointAngles(90, 0, 0)));
            Close(-Vector3.UnitZ, shin);
            var raised = Vector3.Transform(new Vector3(sign, 0, 0),
                AnatomicalJointLimits.Compose("UpperArm_" + side, new JointAngles(0, 90, 0)));
            Close(Vector3.UnitY, raised);
        }

        [Fact]
        public void ComposeAndDecomposeRoundTripInsideTheLimits()
        {
            var random = new Random(7);
            foreach (var bone in HumanoidSkeletonSpec.Bones)
            {
                if (!AnatomicalJointLimits.TryGet(bone.Name, out var limit)) continue;
                for (var i = 0; i < 40; i++)
                {
                    float Pick(AngleRange range) => range.Min + (float)random.NextDouble() * (range.Max - range.Min);
                    var angles = new JointAngles(Pick(limit.Pitch), Pick(limit.Yaw), Pick(limit.Roll));
                    var back = AnatomicalJointLimits.Decompose(bone.Name,
                        AnatomicalJointLimits.Compose(bone.Name, angles));
                    Assert.True(Math.Abs(angles.Pitch - back.Pitch) < .1f && Math.Abs(angles.Yaw - back.Yaw) < .1f &&
                        Math.Abs(angles.Roll - back.Roll) < .1f, $"{bone.Name}: {angles} -> {back}");
                    Assert.False(AnatomicalJointLimits.ClampRotation(bone.Name,
                        AnatomicalJointLimits.Compose(bone.Name, angles), out _), $"{bone.Name}: {angles}");
                }
            }
        }

        [Theory]
        [InlineData("LowerArm_L", -40, 0, 0)]
        [InlineData("LowerArm_R", 170, 0, 0)]
        [InlineData("LowerLeg_L", -25, 0, 0)]
        [InlineData("LowerLeg_R", 60, 30, 0)]
        [InlineData("Hand_R", 0, 0, 120)]
        [InlineData("Hand_L", 120, 0, 0)]
        [InlineData("Neck", 0, 0, 150)]
        [InlineData("Spine", -80, 0, 0)]
        [InlineData("UpperLeg_R", -90, 0, 0)]
        [InlineData("Foot_L", 70, 0, 0)]
        public void ImpossibleRotationsAreClampedIntoRange(string bone, float pitch, float yaw, float roll)
        {
            var impossible = AnatomicalJointLimits.Compose(bone, new JointAngles(pitch, yaw, roll));
            Assert.True(AnatomicalJointLimits.ClampRotation(bone, impossible, out var clamped));
            var angles = AnatomicalJointLimits.Decompose(bone, clamped);
            Assert.True(AnatomicalJointLimits.Limit(bone).Allows(angles, .1f), angles.ToString());
        }

        [Fact]
        public void NonFiniteRotationsResetToBindPose()
        {
            Assert.True(AnatomicalJointLimits.ClampRotation("Head",
                new Quaternion(float.NaN, 0, 0, 1), out var result));
            Assert.Equal(Quaternion.Identity, result);
            Assert.Equal(0, AnatomicalJointLimits.Limit("Head").Pitch.Clamp(float.NaN));
        }

        [Theory]
        [InlineData("L")]
        [InlineData("R")]
        public void WristTwistMovesIntoTheForearmAndKeepsTheHandOrientation(string side)
        {
            var lower = AnatomicalJointLimits.Compose("LowerArm_" + side, new JointAngles(60, 0, 0));
            var hand = AnatomicalJointLimits.Compose("Hand_" + side, new JointAngles(20, 0, 50));
            var world = lower * hand;
            AnatomicalJointLimits.TransferHandTwist(side, ref lower, ref hand);
            Close(Vector3.Transform(Vector3.UnitZ, world), Vector3.Transform(Vector3.UnitZ, lower * hand));
            Close(Vector3.Transform(Vector3.UnitY, world), Vector3.Transform(Vector3.UnitY, lower * hand));
            Assert.Equal(0, AnatomicalJointLimits.Decompose("Hand_" + side, hand).Roll, 1);
            var forearm = AnatomicalJointLimits.Decompose("LowerArm_" + side, lower);
            Assert.Equal(60, forearm.Pitch, 1);
            Assert.Equal(50, forearm.Roll, 1);
        }

        [Fact]
        public void EveryGeneratedCombatPoseIsHumanlyPossible()
        {
            var poses = Manifest.GetProperty("poses").EnumerateObject().ToList();
            Assert.Contains(poses, p => p.Name == "Guarda");
            Assert.Contains(poses, p => p.Name == "Corrida");
            Assert.Contains(poses, p => p.Name.StartsWith("Katana", StringComparison.Ordinal));
            foreach (var pose in poses)
            {
                var angles = pose.Value.GetProperty("angles").EnumerateObject().ToDictionary(a => a.Name,
                    a => new JointAngles(a.Value[0].GetSingle(), a.Value[1].GetSingle(), a.Value[2].GetSingle()));
                var violations = AnatomicalJointLimits.Violations(angles);
                Assert.True(violations.Count == 0, $"{pose.Name}: {string.Join(", ", violations)}");
            }
        }

        [Fact]
        public void ClampPoseFixesOnlyTheImpossibleJoints()
        {
            var pose = new Dictionary<string, JointAngles>
            {
                ["LowerArm_L"] = new JointAngles(-15, 0, 0),
                ["Head"] = new JointAngles(10, 5, 0),
            };
            Assert.Equal(new[] { "LowerArm_L" }, AnatomicalJointLimits.Violations(pose));
            var fixedPose = AnatomicalJointLimits.ClampPose(pose);
            Assert.Empty(AnatomicalJointLimits.Violations(fixedPose));
            Assert.Equal(10, fixedPose["Head"].Pitch);
        }

        [Fact]
        public void SocketsAreCompleteOrthonormalAndParented()
        {
            Assert.Equal(RequiredSockets, HumanoidSkeletonSpec.Sockets.Select(s => s.Id));
            foreach (var socket in HumanoidSkeletonSpec.Sockets)
            {
                Assert.True(HumanoidSkeletonSpec.Contains(socket.Parent), socket.Id);
                Assert.Equal(1, socket.Up.Length(), 4);
                Assert.Equal(1, socket.Forward.Length(), 4);
                Assert.Equal(0, Vector3.Dot(socket.Up, socket.Forward), 4);
            }
            var expected = Manifest.GetProperty("sockets").EnumerateArray().ToList();
            for (var i = 0; i < expected.Count; i++)
            {
                var socket = HumanoidSkeletonSpec.Sockets[i];
                Assert.Equal(Text(expected[i], "name"), socket.Id);
                Assert.Equal(Text(expected[i], "parent"), socket.Parent);
                Close(Vector(expected[i].GetProperty("up")), socket.Up);
                Close(Vector(expected[i].GetProperty("forward")), socket.Forward);
            }
        }

        [Fact]
        public void EquipmentResolvesToSafeCanonicalSockets()
        {
            foreach (EquipmentKind kind in Enum.GetValues(typeof(EquipmentKind)))
            {
                var mount = EquipmentSocketCatalog.Mount(kind);
                Assert.All(mount.Sockets, id => Assert.Equal(id, HumanoidSkeletonSpec.Socket(id).Id));
                Assert.True(EquipmentSocketCatalog.IsSafeOffset(mount.Position), kind.ToString());
            }
            Assert.Equal("Socket_Weapon_R", EquipmentSocketCatalog.Mount(EquipmentKind.Katana).DefaultSocket);
            Assert.Equal("Socket_Sheath_Hip_L", EquipmentSocketCatalog.Mount(EquipmentKind.SheathedKatana).DefaultSocket);
            Assert.True(EquipmentSocketCatalog.Accepts(EquipmentKind.SheathedSword, "Socket_Sheath_Back"));
            Assert.False(EquipmentSocketCatalog.Accepts(EquipmentKind.Cape, "Socket_Weapon_R"));
            // Fio em +X no FBX → +Z no socket; a lâmina continua em +Y.
            var rotation = EquipmentSocketCatalog.Mount(EquipmentKind.Katana).Rotation;
            Close(Vector3.UnitZ, Vector3.Transform(Vector3.UnitX, rotation));
            Close(Vector3.UnitY, Vector3.Transform(Vector3.UnitY, rotation));
        }

        [Theory]
        [InlineData(1, 1, 1, true)]
        [InlineData(100, 100, 100, false)]
        [InlineData(-1, 1, 1, false)]
        [InlineData(1, 1.5f, 1, false)]
        [InlineData(float.NaN, 1, 1, false)]
        public void UnsafeItemScalesAreRejected(float x, float y, float z, bool safe) =>
            Assert.Equal(safe, EquipmentSocketCatalog.IsSafeScale(new Vector3(x, y, z)));

        [Theory]
        [InlineData("mixamorig:Spine2", "UpperChest")]
        [InlineData("mixamorig:LeftForeArm", "LowerArm_L")]
        [InlineData("RightHandPinky3", "LittleDistal_R")]
        [InlineData("RightUpLeg", "UpperLeg_R")]
        [InlineData("Toe.L", "Toes_L")]
        [InlineData("Shoulder.R", "Shoulder_R")]
        [InlineData("Hand_L", "Hand_L")]
        [InlineData("Cloth_01", null)]
        public void ResolvesMixamoAndLegacyNames(string name, string expected) =>
            Assert.Equal(expected, HumanoidSkeletonSpec.ResolveBoneName(name));

        [Fact]
        public void MapsEveryAvatarBoneToAUniqueUnityHumanName()
        {
            var names = HumanoidSkeletonSpec.Bones.Select(b => HumanoidSkeletonSpec.UnityHumanName(b.Name))
                .Where(n => n != null).ToList();
            Assert.Equal(55, names.Count);
            Assert.Equal(names.Count, names.Distinct().Count());
            Assert.Contains("Left Little Distal", names);
            Assert.Contains("RightLowerArm", names);
            Assert.Contains("LeftEye", HumanoidSkeletonSpec.Bones.Select(b => HumanoidSkeletonSpec.UnityHumanName(b.Name)));
        }

        [Fact]
        public void MasterSkeletonValidatesCleanly() =>
            Assert.Empty(SkeletonValidation.Validate(MasterNodes()));

        [Fact]
        public void ValidatorReportsBrokenSkeletons()
        {
            IReadOnlyList<SkeletonIssue> Errors(Func<SkeletonNode, SkeletonNode> change) =>
                SkeletonValidation.Validate(MasterNodes().Select(change).Where(n => n.Name != null).ToList())
                    .Where(i => i.Severity == IssueSeverity.Error).ToList();

            SkeletonNode Change(SkeletonNode n, string bone, string parent = null, Vector3? position = null) =>
                n.Name == bone ? new SkeletonNode(n.Name, parent ?? n.Parent, position ?? n.Position) : n;

            Assert.Contains(Errors(n => n.Name == "Hand_L" ? default : n), i => i.Message.Contains("Hand_L"));
            Assert.Contains(Errors(n => Change(n, "Hand_R", "Spine")), i => i.Message.StartsWith("Hierarquia", StringComparison.Ordinal));
            Assert.Contains(Errors(n => Change(n, "LowerArm_R", position: new Vector3(.9f, 1.4f, 0))),
                i => i.Message.StartsWith("Assimetria", StringComparison.Ordinal));
            Assert.Contains(Errors(n => Change(n, "Neck", position: new Vector3(0, float.NaN, 0))),
                i => i.Message.Contains("não finita"));
            Assert.Contains(Errors(n => Change(n, "Socket_Weapon_R", "Hand_L")), i => i.Message.Contains("Socket_Weapon_R"));
        }

        [Fact]
        public void LegacyRigsOnlyWarnAboutBonesTheMasterAdds()
        {
            var legacy = MasterNodes().Where(n => !n.Name.StartsWith("Socket_", StringComparison.Ordinal) &&
                !n.Name.Contains("Twist") && !n.Name.Contains("Proximal") && !n.Name.Contains("Intermediate") &&
                !n.Name.Contains("Distal") && n.Name != "UpperChest")
                .Select(n => n.Parent == "UpperChest" ? new SkeletonNode(n.Name, "Chest", n.Position) : n).ToList();
            var issues = SkeletonValidation.Validate(legacy);
            Assert.NotEmpty(issues);
            Assert.All(issues, i => Assert.Equal(IssueSeverity.Warning, i.Severity));
        }

        private static List<SkeletonNode> MasterNodes()
        {
            var preset = HumanoidSkeletonSpec.Preset(HumanoidSkeletonSpec.DefaultPreset);
            var joints = HumanoidSkeletonSpec.JointPositions(preset);
            return HumanoidSkeletonSpec.Bones.Select(b => new SkeletonNode(b.Name, b.Parent, joints[b.Name]))
                .Concat(HumanoidSkeletonSpec.Sockets.Select(s =>
                    new SkeletonNode(s.Id, s.Parent, HumanoidSkeletonSpec.SocketPosition(preset, s))))
                .ToList();
        }

        private static string Text(JsonElement element, string name) =>
            element.TryGetProperty(name, out var value) ? value.GetString() : null;

        private static Vector3 Vector(JsonElement element) =>
            new Vector3(element[0].GetSingle(), element[1].GetSingle(), element[2].GetSingle());

        private static void Close(Vector3 expected, Vector3 actual, float tolerance = 1e-3f) =>
            Assert.True(Vector3.Distance(expected, actual) <= tolerance, $"esperado {expected}, obtido {actual}");
    }
}
