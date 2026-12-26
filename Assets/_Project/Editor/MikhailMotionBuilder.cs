using System;
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEditor.Animations;
using UnityEngine;
using VAT.Core.Animation;
using VAT.Runtime.Combat;

namespace VAT.Editor
{
    internal static class MikhailMotionBuilder
    {
        private const string Scenes = "Assets/_Project/Scenes";
        private static readonly string[] Axes = { "x", "y", "z", "w" };
        private static readonly string[] Bones = { "hips", "spine", "chest", "head", "upL", "upR", "foL",
            "foR", "haL", "haR", "thL", "thR", "shL", "shR", "ftL", "ftR" };
        private static readonly Dictionary<string, Vector3> Ready = new()
        {
            ["upL"] = new Vector3(-7, 0, -76), ["upR"] = new Vector3(-9, 0, 73),
            ["foL"] = new Vector3(-10, 0, 0), ["foR"] = new Vector3(-13, 0, 0)
        };

        internal static bool Attach(FighterController fighter, GameObject skin, TextAsset motion, string heroId = "mikhail")
        {
            var root = fighter.transform;
            var transforms = skin.GetComponentsInChildren<Transform>(true);
            var joints = Bones.ToDictionary(name => name, name => transforms.FirstOrDefault(t => t.name == name));
            var skinMesh = skin.GetComponentsInChildren<SkinnedMeshRenderer>(true)
                .OrderByDescending(mesh => mesh.name == "body").FirstOrDefault();
            if (skinMesh == null || joints.Values.Any(bone => bone == null))
            {
                Debug.LogWarning($"VAT: {heroId} não tem a malha e todos os ossos do rig exportado do vatBattles.", skin);
                return false;
            }

            var library = BasicMotionLibrary.ParseMotionText(motion.text);
            var errors = BasicMotionLibrary.ValidateLibrary(library);
            if (errors.Count != 0) throw new FormatException(string.Join("\n", errors));
            heroId = heroId.ToLowerInvariant();
            bool legacy = heroId == "mikhail";
            var profile = BasicMotionLibrary.ProfileFor(heroId);
            var armAxis = Vector3.ProjectOnPlane(joints["haR"].position - joints["haL"].position, root.up);
            var forward = Vector3.Cross(armAxis, root.up);
            if (forward.sqrMagnitude > .001f)
                skin.transform.rotation = Quaternion.FromToRotation(forward, root.forward) * skin.transform.rotation;
            skin.transform.position += root.up * (root.position.y - skinMesh.bounds.min.y);

            foreach (var importedAnimator in skin.GetComponentsInChildren<Animator>(true))
                importedAnimator.enabled = false;

            var (socket, trail) = AttachWeapon(root, transforms, joints["haR"]);
            MountSheath(root, transforms);
            var player = legacy ? root.gameObject.AddComponent<Animation>() : null;
            if (player != null)
            {
                player.playAutomatically = false;
                player.cullingType = AnimationCullingType.AlwaysAnimate;
            }

            const string folderName = "HumanoidBasicMotion";
            string folder = $"{Scenes}/{folderName}";
            if (!AssetDatabase.IsValidFolder(folder)) AssetDatabase.CreateFolder(Scenes, folderName);
            string clips = $"{folder}/{heroId}";
            if (!AssetDatabase.IsValidFolder(clips)) AssetDatabase.CreateFolder(folder, heroId);

            var animatorClips = new Dictionary<string, AnimationClip>();
            foreach (var source in library.Values)
            {
                bool skill = IsMikhailTechnique(source.Name);
                if (skill && !legacy) continue;
                var clip = Bake(source, source.Name, root, joints, socket, profile, library["Idle"].Frames[0], skill, false);
                Save(clip);
                if (source.Name == "Dash_Side")
                    Save(Bake(source, "Dash_Side_Left", root, joints, socket, profile, library["Idle"].Frames[0], false, true));
            }

            void Save(AnimationClip clip)
            {
                if (legacy)
                {
                    var copy = UnityEngine.Object.Instantiate(clip);
                    copy.name = clip.name;
                    copy.legacy = true;
                    copy.wrapMode = clip.wrapMode;
                    string name = copy.name;
                    var legacyAsset = SaveClip(copy, $"{clips}/{name}.legacy.anim");
                    player.AddClip(legacyAsset, name);
                }
                if (!IsMikhailTechnique(clip.name))
                {
                    string name = clip.name;
                    animatorClips.Add(name, SaveClip(clip, $"{clips}/{name}.anim"));
                }
                else UnityEngine.Object.DestroyImmediate(clip);
            }

            var animator = root.gameObject.AddComponent<Animator>();
            animator.runtimeAnimatorController = CreateController(clips, animatorClips, library);
            animator.applyRootMotion = false;
            animator.cullingMode = AnimatorCullingMode.AlwaysAnimate;
            animator.enabled = !legacy;

            var motionPlayer = root.gameObject.AddComponent<MikhailMotion>();
            motionPlayer.Configure(player, animator, skin.transform.parent, socket, trail, legacy,
                library["Walk"].Speed, library["Run"].Speed, library["Sprint"].Speed);
            if (legacy)
            {
                motionPlayer.SetInkMaterial(InkMaterial());
                motionPlayer.SetRigBones(Palm(transforms, root, joints["haL"], "L"), joints["foR"],
                    Forefoot(root, joints["ftL"], "L"), Forefoot(root, joints["ftR"], "R"));
                var carry = new GameObject("Weapon_Carry").transform;
                carry.SetParent(joints["hips"], false);
                carry.SetPositionAndRotation(carry.parent.position + root.right * .26f - root.forward * .12f,
                    Quaternion.LookRotation(root.up, -root.forward - root.up * .5f));
                motionPlayer.SetCannonRig(Palm(transforms, root, joints["haR"], "R"), carry,
                    library[MikhailMotion.Cannon].Impact);
            }
            else motionPlayer.SetRigBones(joints["haL"], joints["foR"], joints["ftL"], joints["ftR"]);
            if (player != null) player.clip = player.GetClip("Idle");
            (player != null ? player.clip : animatorClips["Idle"]).SampleAnimation(root.gameObject, 0);
            return true;
        }

        private static bool IsMikhailTechnique(string name) =>
            name == MikhailMotion.Wakaze || Array.IndexOf(MikhailMotion.SkillNames, name) >= 0;

        internal static Transform Palm(Transform[] transforms, Transform root, Transform hand, string side)
        {
            var baseIndex = transforms.First(t => t.name == "f10" + side).position;
            var baseLittle = transforms.First(t => t.name == "f40" + side).position;
            var palmCenter = (baseIndex + baseLittle) * .5f;
            var across = baseLittle - baseIndex;
            var normal = Vector3.Cross(across, palmCenter - hand.position).normalized;
            if (Vector3.Dot(normal, -root.up) < 0) normal = -normal;
            return Socket("Palm_" + side, hand, Vector3.Lerp(hand.position, palmCenter, .65f) + normal * .014f, normal);
        }

        internal static Transform Socket(string name, Transform bone, Vector3 position, Vector3 normal)
        {
            var socket = new GameObject(name).transform;
            socket.SetParent(bone, false);
            socket.SetPositionAndRotation(position, Quaternion.LookRotation(normal,
                Mathf.Abs(Vector3.Dot(normal, Vector3.up)) > .99f ? Vector3.forward : Vector3.up));
            return socket;
        }

        internal static Vector3 BladeEnd(Mesh mesh, int axis, bool positive)
        {
            using var snapshot = MeshUtility.AcquireReadOnlyMeshData(mesh);
            using var positions = new Unity.Collections.NativeArray<Vector3>(mesh.vertexCount, Unity.Collections.Allocator.Temp);
            snapshot[0].GetVertices(positions);
            var end = positions[0];
            foreach (var vertex in positions)
                if (positive ? vertex[axis] > end[axis] : vertex[axis] < end[axis]) end = vertex;
            return end;
        }

        private static Transform Forefoot(Transform root, Transform foot, string side)
        {
            return Socket("Forefoot_" + side, foot, foot.position + root.forward * .09f - root.up * .045f, root.forward);
        }

        private static (Transform Socket, TrailRenderer Trail) AttachWeapon(Transform root, Transform[] transforms, Transform hand)
        {
            var weapon = transforms.FirstOrDefault(t => t.name.StartsWith("weapon", StringComparison.OrdinalIgnoreCase)
                && t.GetComponent<MeshFilter>()?.sharedMesh != null);
            if (weapon == null) return (CreateWeaponSocket(root, hand), null);

            var socket = MountWeapon(root, hand, weapon, out var bladeTip);
            var tip = new GameObject("Blade Trail").transform;
            tip.SetParent(socket, false);
            tip.position = bladeTip;
            var trail = tip.gameObject.AddComponent<TrailRenderer>();
            trail.emitting = false;
            trail.time = .19f;
            trail.startWidth = .11f;
            trail.endWidth = .015f;
            var shader = Shader.Find("VAT/Anime VFX Trail");
            if (shader != null)
            {
                const string path = Scenes + "/MikhailTrail.mat";
                var material = AssetDatabase.LoadAssetAtPath<Material>(path);
                if (material == null)
                {
                    material = new Material(shader);
                    AssetDatabase.CreateAsset(material, path);
                }
                trail.sharedMaterial = material;
            }
            return (socket, trail);
        }

        internal static void SetReadyPose(Transform root, Transform[] rig)
        {
            foreach (var entry in Ready)
            {
                var bone = rig.FirstOrDefault(t => t.name == entry.Key);
                if (bone != null)
                    bone.localRotation = PoseRotation(entry.Value, Quaternion.Inverse(bone.parent.rotation) * root.rotation)
                        * bone.localRotation;
            }
        }

        internal static Transform MountWeapon(Transform root, Transform hand, Transform weapon, out Vector3 tip)
        {
            var socket = CreateWeaponSocket(root, hand);
            tip = MountPiece(weapon, socket, root.up, .80f, true);
            return socket;
        }

        private static Transform CreateWeaponSocket(Transform root, Transform hand)
        {
            var socket = new GameObject("Weapon_R").transform;
            socket.SetParent(hand, false);
            socket.SetPositionAndRotation(hand.position, root.rotation * Quaternion.Euler(85, 0, 0));
            var bones = hand.GetComponentsInChildren<Transform>(true);
            Transform Finger(int digit, int joint) =>
                Array.Find(bones, bone => bone.name == $"f{digit}{joint}R");
            var index = Finger(1, 0);
            var middle = Finger(2, 0);
            var middleTip = Finger(2, 1);
            var ring = Finger(3, 0);
            var little = Finger(4, 0);
            if (index == null || middle == null || middleTip == null || ring == null || little == null)
                return socket;

            var knuckles = (middle.position + ring.position) * .5f;
            var along = Vector3.ProjectOnPlane(knuckles - hand.position, root.up).normalized;
            var across = Vector3.ProjectOnPlane(index.position - little.position, along).normalized;
            if (along.sqrMagnitude < .001f || across.sqrMagnitude < .001f) return socket;

            var palmNormal = Vector3.Cross(along, across);
            if (Vector3.Dot(palmNormal, root.up) < 0) palmNormal = -palmNormal;
            float segment = Vector3.Distance(middle.position, middleTip.position);
            var blade = (across + .18f * along).normalized;
            socket.SetPositionAndRotation(knuckles + segment * (.55f * along - .85f * palmNormal),
                Quaternion.LookRotation(palmNormal, blade));
            var curlAxis = Vector3.Cross(along, -palmNormal);
            for (int digit = 0; digit < 5; digit++)
            for (int joint = 0; joint < 3; joint++)
            {
                var finger = Finger(digit, joint);
                if (finger == null) continue;
                var axis = digit == 0 ? along : curlAxis;
                float curl = digit == 0 ? (joint == 0 ? -28 : -30) : (joint == 0 ? 56 : joint == 1 ? 74 : 48);
                finger.localRotation = Quaternion.AngleAxis(curl, finger.parent.InverseTransformDirection(axis)) *
                    finger.localRotation;
            }
            return socket;
        }

        internal static Vector3 MountPiece(Transform piece, Transform socket, Vector3 characterUp, float handleOffset, bool meshTip = false)
        {
            var bounds = piece.GetComponent<MeshFilter>().sharedMesh.bounds;
            int longest = bounds.size.x > bounds.size.y ? 0 : 1;
            if (bounds.size.z > bounds.size[longest]) longest = 2;
            var direction = Vector3.zero;
            direction[longest] = 1;
            var pieceAxis = piece.TransformDirection(direction);
            float sign = Vector3.Dot(pieceAxis, characterUp) >= 0 ? 1f : -1f;
            var grip = bounds.center;
            grip[longest] -= bounds.extents[longest] * sign * handleOffset;
            var offset = piece.position - piece.TransformPoint(grip);
            piece.SetParent(socket, true);
            var rotation = Quaternion.FromToRotation(pieceAxis * sign, socket.up);
            piece.rotation = rotation * piece.rotation;
            piece.position = socket.position + rotation * offset;
            var end = bounds.center;
            end[longest] += bounds.extents[longest] * sign;
            return piece.TransformPoint(meshTip ? BladeEnd(piece.GetComponent<MeshFilter>().sharedMesh, longest, sign > 0) : end);
        }

        internal static void MountSheath(Transform root, Transform[] rig)
        {
            var sheath = rig.FirstOrDefault(bone => bone.name == "sheath");
            var hips = rig.FirstOrDefault(bone => bone.name == "hips");
            if (hips == null || sheath == null || !sheath.TryGetComponent<MeshFilter>(out var caseMesh) ||
                caseMesh.sharedMesh == null) return;

            var belt = new GameObject("Bainha").transform;
            belt.SetParent(hips, false);
            belt.position += -.22f * root.right + .06f * root.up;
            belt.rotation = Quaternion.LookRotation(root.up, -.15f * root.right - .46f * root.up - root.forward);
            MountPiece(sheath, belt, root.up, .65f);
        }

        internal static Material InkMaterial()
        {
            const string path = Scenes + "/MikhailInkEnergy.mat";
            var ink = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (ink != null) return ink;
            var shader = Shader.Find("VAT/Ink Energy");
            if (shader == null) return null;
            ink = new Material(shader);
            AssetDatabase.CreateAsset(ink, path);
            return ink;
        }

        private static Quaternion PoseRotation(Vector3 angle, Quaternion toParent) =>
            Quaternion.AngleAxis(-angle.z, toParent * Vector3.forward) *
            Quaternion.AngleAxis(-angle.y, toParent * Vector3.up) *
            Quaternion.AngleAxis(angle.x, toParent * Vector3.right);

        private static AnimationClip Bake(BasicMotionClip source, string name, Transform root,
            Dictionary<string, Transform> joints, Transform socket, HeroStrideProfile profile, MotionFrame idle,
            bool skill, bool mirror)
        {
            var clip = new AnimationClip { name = name, frameRate = 60,
                wrapMode = source.IsLoop ? WrapMode.Loop : WrapMode.ClampForever };
            var settings = AnimationUtility.GetAnimationClipSettings(clip);
            settings.loopTime = source.IsLoop;
            AnimationUtility.SetAnimationClipSettings(clip, settings);

            var bind = joints.ToDictionary(pair => pair.Key, pair => pair.Value.localRotation);
            var axes = joints.ToDictionary(pair => pair.Key,
                pair => Quaternion.Inverse(pair.Value.parent.rotation) * root.rotation);
            var curves = joints.ToDictionary(pair => pair.Key, _ => Axes.Select(axis => new AnimationCurve()).ToArray());
            var socketBind = socket.localRotation;
            var grip = Axes.Select(_ => new AnimationCurve()).ToArray();
            var hipPosition = new[] { new AnimationCurve(), new AnimationCurve(), new AnimationCurve() };
            var hips = joints["hips"];
            var bindHip = hips.localPosition;
            var hipUp = hips.parent.InverseTransformVector(root.up);
            var hipForward = hips.parent.InverseTransformVector(root.forward);
            var soles = new[] { "L", "R" }.ToDictionary(side => side, side => root.InverseTransformPoint(joints["ft" + side].position));
            var feet = new[] { "L", "R" }.ToDictionary(side => side,
                side => Quaternion.Inverse(root.rotation) * joints["ft" + side].rotation);
            bool stride = source.Speed > 0;
            var frames = source.Frames.AsEnumerable();
            if (stride)
            {
                int count = Mathf.CeilToInt(clip.frameRate * source.Duration);
                float duty = BasicMotionLibrary.Duty(source.Duration * source.Speed);
                var phases = Enumerable.Range(0, count + 1).Select(i => i / (float)count)
                    .Concat(new[] { duty, .5f, (duty + .5f) % 1 }).Distinct().OrderBy(phase => phase);
                frames = phases.Select(phase => BasicMotionLibrary.ApplyHeroProfile(new MotionFrame(phase), profile, source.Speed));
            }

            foreach (var frame in frames)
            {
                float time = frame.Phase * source.Duration;
                bool idleEndpoint = !stride && frame.IsEmpty && frame.Phase is 0 or 1;
                var pose = idleEndpoint ? idle : frame;
                bool skillPose = skill && !idleEndpoint;
                bool mirroredPose = mirror && !idleEndpoint;
                hips.localPosition = bindHip + hipUp * pose.HipHeight + hipForward * pose.HipForward;
                foreach (string joint in Bones)
                {
                    string key = mirroredPose && (joint.EndsWith("L", StringComparison.Ordinal) || joint.EndsWith("R", StringComparison.Ordinal))
                        ? joint.Substring(0, joint.Length - 1) + (joint.EndsWith("L", StringComparison.Ordinal) ? "R" : "L") : joint;
                    pose.Angles.TryGetValue(key, out var angle);
                    if (mirroredPose) angle = (angle.Pitch, -angle.Twist, -angle.Roll);
                    Ready.TryGetValue(joint, out var ready);
                    angle = (angle.Pitch + (source.Hang ? 0 : ready.x), angle.Twist,
                        angle.Roll + ready.z - (source.Hang ? (joint == "upR" ? 10 : joint == "upL" ? -10 : 0) : 0));
                    if (!skillPose) angle = HumanoidJointLimits.ClampBoneEuler(joint, angle.Pitch, angle.Twist, angle.Roll);
                    var basis = axes[joint];
                    var pitch = Quaternion.AngleAxis(angle.Pitch, basis * Vector3.right);
                    var yaw = Quaternion.AngleAxis(-angle.Twist, basis * Vector3.up);
                    var roll = Quaternion.AngleAxis(-angle.Roll, basis * Vector3.forward);
                    if (!skillPose && (joint is "foL" or "foR"))
                    {
                        float side = joint == "foR" ? 1 : -1;
                        pitch = Quaternion.AngleAxis(angle.Pitch, basis * (Vector3.up * side));
                        yaw = Quaternion.AngleAxis(angle.Twist, basis * (Vector3.right * side));
                        joints[joint].localRotation = pitch * yaw * bind[joint];
                    }
                    else
                        joints[joint].localRotation = !skillPose && (joint is "upL" or "upR")
                            ? pitch * yaw * roll * bind[joint]
                            : roll * yaw * pitch * bind[joint];
                }

                if (stride || idleEndpoint || source.Name == "Idle")
                {
                    (float Height, float Forward, float Pitch, float Spread) Step(string side)
                    {
                        if (!stride)
                            return side == "L" ? (0, .15f, 0, -.07f) : (0, -.12f, 0, .07f);
                        var step = BasicMotionLibrary.FootAt(frame.Phase + (side == "L" ? 0 : .5f),
                            source.Speed, source.Duration, profile.Knee);
                        return (step.Height, step.Forward, step.Pitch, 0);
                    }
                    var steps = soles.Keys.ToDictionary(side => side, Step);
                    var targets = steps.ToDictionary(item => item.Key, item => root.TransformPoint(soles[item.Key]
                        + new Vector3(item.Value.Spread, item.Value.Height, item.Value.Forward)));
                    float drop = soles.Keys.Max(side => RequiredHipDrop(root.up, joints["th" + side],
                        joints["sh" + side], joints["ft" + side], targets[side]));
                    hips.localPosition -= hipUp * drop;
                    foreach (var side in soles.Keys)
                    {
                        SolveLeg(root, joints["th" + side], joints["sh" + side], joints["ft" + side],
                            targets[side], root.rotation * Quaternion.Euler(steps[side].Pitch, 0, 0) * feet[side]);
                    }
                }

                foreach (string joint in Bones)
                for (int i = 0; i < Axes.Length; i++)
                    curves[joint][i].AddKey(new Keyframe(time, joints[joint].localRotation[i], 0, 0));
                socket.localRotation = socketBind;
                if (!skillPose) MikhailMotion.KeepBladeAhead(socket, joints["foR"]);
                for (int i = 0; i < Axes.Length; i++)
                    grip[i].AddKey(new Keyframe(time, socket.localRotation[i], 0, 0));
                for (int axis = 0; axis < 3; axis++)
                    hipPosition[axis].AddKey(new Keyframe(time, hips.localPosition[axis], 0, 0));
            }

            hips.localPosition = bindHip;
            socket.localRotation = socketBind;
            foreach (string joint in Bones) joints[joint].localRotation = bind[joint];
            foreach (string joint in Bones)
            {
                var path = AnimationUtility.CalculateTransformPath(joints[joint], root);
                for (int i = 0; i < Axes.Length; i++)
                    SetCurve(clip, path, "localRotation." + Axes[i], curves[joint][i], stride);
            }
            var hipPath = AnimationUtility.CalculateTransformPath(hips, root);
            var socketPath = AnimationUtility.CalculateTransformPath(socket, root);
            for (int i = 0; i < Axes.Length; i++)
                SetCurve(clip, socketPath, "localRotation." + Axes[i], grip[i], stride);
            for (int axis = 0; axis < 3; axis++)
                SetCurve(clip, hipPath, "localPosition." + Axes[axis], hipPosition[axis], stride);

            clip.EnsureQuaternionContinuity();
            if (source.Impact >= 0)
                clip.AddEvent(new AnimationEvent { time = source.Impact, functionName = "OnMikhailImpact",
                    stringParameter = name, messageOptions = SendMessageOptions.RequireReceiver });
            if (name == MikhailMotion.Hound || name == MikhailMotion.Wakaze)
                clip.AddEvent(new AnimationEvent { time = name == MikhailMotion.Hound ? .13f : .23f,
                    functionName = "OnSkillStep", stringParameter = name });
            return clip;
        }

        private static void SolveLeg(Transform root, Transform thigh, Transform shin, Transform foot,
            Vector3 target, Quaternion footRotation)
        {
            var hip = thigh.position;
            float upper = Vector3.Distance(hip, shin.position);
            float lower = Vector3.Distance(shin.position, foot.position);
            var delta = target - hip;
            var axis = delta.normalized;
            float min = Mathf.Sqrt(upper * upper + lower * lower +
                2 * upper * lower * Mathf.Cos(HumanoidJointLimits.Knee * Mathf.Deg2Rad));
            float reach = Mathf.Clamp(delta.magnitude, min, (upper + lower) * .9999f);
            float along = (upper * upper - lower * lower + reach * reach) / (2 * reach);
            var pole = Vector3.ProjectOnPlane(root.forward, axis).normalized;
            var knee = hip + axis * along + pole * Mathf.Sqrt(Mathf.Max(0, upper * upper - along * along));
            thigh.rotation = Quaternion.FromToRotation(shin.position - hip, knee - hip) * thigh.rotation;
            shin.rotation = Quaternion.FromToRotation(foot.position - shin.position,
                hip + axis * reach - shin.position) * shin.rotation;
            foot.rotation = footRotation;
        }

        private static float RequiredHipDrop(Vector3 up, Transform thigh, Transform shin, Transform foot, Vector3 target)
        {
            float reach = (Vector3.Distance(thigh.position, shin.position)
                + Vector3.Distance(shin.position, foot.position)) * .995f;
            var offset = thigh.position - target;
            float height = Vector3.Dot(offset, up);
            float horizontal = (offset - up * height).sqrMagnitude;
            return Mathf.Max(0, height - Mathf.Sqrt(Mathf.Max(0, reach * reach - horizontal)));
        }

        private static void SetCurve(AnimationClip clip, string path, string property, AnimationCurve curve, bool linear)
        {
            if (linear)
                for (int i = 0; i < curve.length; i++)
                {
                    AnimationUtility.SetKeyLeftTangentMode(curve, i, AnimationUtility.TangentMode.Linear);
                    AnimationUtility.SetKeyRightTangentMode(curve, i, AnimationUtility.TangentMode.Linear);
                }
            AnimationUtility.SetEditorCurve(clip, EditorCurveBinding.FloatCurve(path, typeof(Transform), property), curve);
        }

        private static AnimationClip SaveClip(AnimationClip clip, string path)
        {
            var asset = AssetDatabase.LoadAssetAtPath<AnimationClip>(path);
            if (asset == null)
            {
                AssetDatabase.CreateAsset(clip, path);
                return clip;
            }
            EditorUtility.CopySerialized(clip, asset);
            asset.name = clip.name;
            EditorUtility.SetDirty(asset);
            UnityEngine.Object.DestroyImmediate(clip);
            return asset;
        }

        private static AnimatorController CreateController(string folder, Dictionary<string, AnimationClip> clips,
            IReadOnlyDictionary<string, BasicMotionClip> library)
        {
            string path = $"{folder}/HumanoidBasicMotion.controller";
            var controller = AssetDatabase.LoadAssetAtPath<AnimatorController>(path)
                ?? AnimatorController.CreateAnimatorControllerAtPath(path);
            var graph = controller.layers[0].stateMachine;
            foreach (var transition in graph.anyStateTransitions) graph.RemoveAnyStateTransition(transition);
            foreach (var state in graph.states)
            {
                if (state.state.motion is BlendTree previous) UnityEngine.Object.DestroyImmediate(previous, true);
                graph.RemoveState(state.state);
            }
            controller.parameters = Array.Empty<AnimatorControllerParameter>();
            controller.AddParameter("Speed", AnimatorControllerParameterType.Float);
            controller.AddParameter(new AnimatorControllerParameter
                { name = "StrideRate", type = AnimatorControllerParameterType.Float, defaultFloat = 1 });

            var locomotion = graph.AddState("Locomotion");
            graph.defaultState = locomotion;
            var blend = new BlendTree { name = "Locomotion", blendType = BlendTreeType.Simple1D,
                blendParameter = "Speed", useAutomaticThresholds = false };
            AssetDatabase.AddObjectToAsset(blend, controller);
            foreach (string name in new[] { "Idle", "Walk", "Run", "Sprint" })
                blend.AddChild(clips[name], library[name].Speed);
            locomotion.motion = blend;
            locomotion.speedParameter = "StrideRate";
            locomotion.speedParameterActive = true;
            AddEntry(locomotion);
            foreach (var entry in clips.Where(item => item.Key is not ("Idle" or "Walk" or "Run" or "Sprint")))
            {
                var state = graph.AddState(entry.Key);
                state.motion = entry.Value;
                AddEntry(state);
            }
            return controller;

            void AddEntry(AnimatorState state)
            {
                string trigger = "Play_" + state.name;
                controller.AddParameter(trigger, AnimatorControllerParameterType.Trigger);
                var transition = graph.AddAnyStateTransition(state);
                transition.canTransitionToSelf = true;
                transition.hasExitTime = false;
                transition.hasFixedDuration = true;
                transition.duration = .055f;
                transition.AddCondition(AnimatorConditionMode.If, 0, trigger);
            }
        }
    }
}
