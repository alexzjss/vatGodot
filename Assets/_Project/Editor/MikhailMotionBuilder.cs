using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using UnityEditor;
using UnityEngine;
using VAT.Runtime.Combat;

namespace VAT.Editor
{
    internal static class MikhailMotionBuilder
    {
        private const string ClipFolder = "Assets/_Project/Scenes/MikhailMotion";
        private static readonly string[] Axes = { "x", "y", "z", "w" };
        private static readonly string[] Bones = { "hips", "spine", "chest", "head", "upL", "upR", "foL",
            "foR", "haL", "haR", "thL", "thR", "shL", "shR", "ftL", "ftR" };
        private static readonly Dictionary<string, Vector3> Ready = new Dictionary<string, Vector3>
        {
            ["upL"] = new Vector3(-7, 0, -76), ["upR"] = new Vector3(-9, 0, 73),
            ["foL"] = new Vector3(-10, 0, 0), ["foR"] = new Vector3(-13, 0, 0)
        };

        internal static void Attach(FighterController fighter, GameObject skin, TextAsset motion)
        {
            var root = fighter.transform;
            var transforms = skin.GetComponentsInChildren<Transform>(true);
            var skinMesh = transforms.First(t => t.name == "body").GetComponent<SkinnedMeshRenderer>();
            var hand = transforms.First(t => t.name == "haR");
            var leftHand = transforms.First(t => t.name == "haL");
            var armAxis = Vector3.ProjectOnPlane(hand.position - leftHand.position, root.up);
            var forward = Vector3.Cross(armAxis, root.up);
            if (forward.sqrMagnitude > .001f)
                skin.transform.rotation = Quaternion.FromToRotation(forward, root.forward) * skin.transform.rotation;
            skin.transform.position += root.up * (root.position.y - skinMesh.bounds.min.y);

            foreach (var animator in skin.GetComponentsInChildren<Animator>(true))
                animator.enabled = false;
            var weapon = transforms.First(t => t.name == "weapon");
            var socket = MountWeapon(root, hand, weapon, out var bladeTip);
            var tip = new GameObject("Blade Trail").transform;
            tip.SetParent(socket, false);
            tip.position = bladeTip;
            var trail = tip.gameObject.AddComponent<TrailRenderer>();
            trail.emitting = false;
            trail.time = .16f;
            trail.startWidth = .11f;
            trail.endWidth = .015f;
            var trailShader = Shader.Find("VAT/Anime VFX Trail");
            if (trailShader != null)
            {
                var materialPath = "Assets/_Project/Scenes/MikhailTrail.mat";
                var material = AssetDatabase.LoadAssetAtPath<Material>(materialPath);
                if (material == null)
                {
                    material = new Material(trailShader);
                    AssetDatabase.CreateAsset(material, materialPath);
                }
                trail.sharedMaterial = material;
            }

            var player = fighter.gameObject.AddComponent<Animation>();
            player.playAutomatically = false;
            player.cullingType = AnimationCullingType.AlwaysAnimate;
            if (!AssetDatabase.IsValidFolder(ClipFolder))
                AssetDatabase.CreateFolder("Assets/_Project/Scenes", "MikhailMotion");

            foreach (var section in motion.text.Split('@').Skip(1))
            {
                var lines = section.Split('\n', StringSplitOptions.RemoveEmptyEntries)
                    .Select(line => line.Trim()).Where(line => line.Length > 0).ToArray();
                var header = Words(lines[0]);
                var length = Number(header[1]);
                var impact = header[2] == "-" ? -1 : Number(header[2]);
                var isLoop = header[0] == "Idle" || header[0] == "Walk" || header[0] == "Run";
                var clip = new AnimationClip { name = header[0], legacy = true, frameRate = 60,
                    wrapMode = isLoop ? WrapMode.Loop : WrapMode.ClampForever };
                var frames = lines.Skip(1).Select(line =>
                {
                    var fields = Words(line);
                    var rotations = fields.Skip(1).Select(field => field.Split(':')).ToDictionary(pair => pair[0],
                        pair => Vector(pair[1].Split(',').Select(Number).ToArray()));
                    return (Time: Number(fields[0]) * length, Rotations: rotations);
                }).ToArray();

                foreach (var boneName in Bones)
                {
                    var bone = transforms.First(t => t.name == boneName);
                    var path = AnimationUtility.CalculateTransformPath(bone, root);
                    var toParent = Quaternion.Inverse(bone.parent.rotation) * root.rotation;
                    var curves = Axes.Select(_ => new AnimationCurve()).ToArray();
                    Ready.TryGetValue(boneName, out var ready);
                    foreach (var frame in frames)
                    {
                        frame.Rotations.TryGetValue(boneName, out var angle);
                        angle += ready;
                        var q = PoseRotation(angle, toParent) * bone.localRotation;
                        for (int i = 0; i < Axes.Length; i++) curves[i].AddKey(new Keyframe(frame.Time, q[i], 0, 0));
                    }
                    for (int i = 0; i < Axes.Length; i++)
                        clip.SetCurve(path, typeof(Transform), "localRotation." + Axes[i], curves[i]);
                }
                clip.EnsureQuaternionContinuity();
                if (impact >= 0)
                    clip.AddEvent(new AnimationEvent { time = impact, functionName = "OnMikhailImpact",
                        stringParameter = clip.name, messageOptions = SendMessageOptions.RequireReceiver });
                var assetPath = $"{ClipFolder}/{clip.name}.anim";
                var asset = AssetDatabase.LoadAssetAtPath<AnimationClip>(assetPath);
                if (asset == null)
                {
                    AssetDatabase.CreateAsset(clip, assetPath);
                    asset = clip;
                }
                else
                {
                    EditorUtility.CopySerialized(clip, asset);
                    EditorUtility.SetDirty(asset);
                    UnityEngine.Object.DestroyImmediate(clip);
                }
                player.AddClip(asset, asset.name);
            }
            var motionPlayer = fighter.gameObject.AddComponent<MikhailMotion>();
            motionPlayer.Configure(player, socket, trail);
            motionPlayer.SetSkillBones(leftHand, transforms.First(t => t.name == "ftL"),
                transforms.First(t => t.name == "ftR"));
            player.clip = player.GetClip("Idle");
            player.clip.SampleAnimation(fighter.gameObject, 0);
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
            var socket = new GameObject("Weapon_R").transform;
            socket.SetParent(hand, false);
            socket.SetPositionAndRotation(hand.position, root.rotation * Quaternion.Euler(85, 0, 0));
            tip = MountPiece(weapon, socket, root.up, .80f);
            return socket;
        }

        internal static Vector3 MountPiece(Transform piece, Transform socket, Vector3 characterUp, float handleOffset)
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
            return piece.TransformPoint(end);
        }

        private static Quaternion PoseRotation(Vector3 angle, Quaternion toParent) =>
            Quaternion.AngleAxis(-angle.z, toParent * Vector3.forward) *
            Quaternion.AngleAxis(-angle.y, toParent * Vector3.up) *
            Quaternion.AngleAxis(angle.x, toParent * Vector3.right);

        private static string[] Words(string text) => text.Split(' ', StringSplitOptions.RemoveEmptyEntries);
        private static float Number(string value) => float.Parse(value, CultureInfo.InvariantCulture);
        private static Vector3 Vector(float[] xyz) => new Vector3(xyz[0], xyz[1], xyz[2]);
    }
}
