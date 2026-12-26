using System;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Demo
{
    public sealed class MikhailHumanoidRig : MonoBehaviour
    {
        private Avatar generatedAvatar;
        public Animator Animator { get; private set; }
        public Transform Socket { get; private set; }
        public Transform Katana { get; private set; }
        public Transform CastHand { get; private set; }
        public Vector3 BladeRoot => Katana.TransformPoint(0, 0, 0);
        public Vector3 BladeTip => Katana.TransformPoint(0, .80f, 0);

        public void Build(GameObject model, GameObject weapon, RuntimeAnimatorController controller,
            Material cloth, Material steel, Material grip)
        {
            GameObject skin = model ? Instantiate(model, transform, false) : null;
            Animator = skin ? skin.GetComponentInChildren<Animator>() : null;
            if (!Animator || !Animator.avatar || !Animator.avatar.isValid || !Animator.avatar.isHuman)
            {
                if (skin) { skin.SetActive(false); Destroy(skin); }
                skin = new GameObject("Mikhail • modelo de contingência");
                skin.transform.SetParent(transform, false);
                Animator = skin.AddComponent<Animator>();
            }

            var bones = new Dictionary<string, Transform>();
            foreach (string name in HumanoidBoneCatalog.Bones)
            {
                string humanName = HumanName(name);
                Transform bone = Animator.avatar && Enum.TryParse(humanName, out HumanBodyBones mapped)
                    ? Animator.GetBoneTransform(mapped) : null;
                bones.Add(name, bone ? bone : Bone(name, bones, skin.transform));
            }

            if (!Animator.avatar)
            {
                generatedAvatar = AvatarBuilder.BuildHumanAvatar(skin, new HumanDescription
                {
                    human = bones.Select(entry => new HumanBone
                    {
                        humanName = MappingName(entry.Key), boneName = entry.Value.name,
                        limit = new HumanLimit { useDefaultValues = true }
                    }).ToArray(),
                    skeleton = skin.GetComponentsInChildren<Transform>().Select(bone => new SkeletonBone
                    {
                        name = bone.name, position = bone.localPosition, rotation = bone.localRotation,
                        scale = bone.localScale
                    }).ToArray(),
                    upperArmTwist = .5f, lowerArmTwist = .5f, upperLegTwist = .5f, lowerLegTwist = .5f,
                    armStretch = .05f, legStretch = .05f, feetSpacing = 0
                });
                Animator.avatar = generatedAvatar;
                MakeProxy(bones, cloth, steel);
            }
            else
            {
                foreach (var renderer in skin.GetComponentsInChildren<Renderer>())
                {
                    if (renderer.name.IndexOf("Katana", StringComparison.OrdinalIgnoreCase) >= 0)
                        renderer.enabled = false;
                    if (renderer is SkinnedMeshRenderer skinned) skinned.updateWhenOffscreen = true;
                }
            }

            var hand = bones[HumanoidBoneCatalog.WeaponHand];
            var gripAnchor = hand.Find("WeaponMount.R");
            var right = hand.name == HumanoidBoneCatalog.WeaponHand
                ? hand : Anchor(HumanoidBoneCatalog.WeaponHand, hand, Vector3.zero);
            CastHand = bones["Hand_L"];
            Socket = Anchor(HumanoidBoneCatalog.WeaponSocket, right,
                gripAnchor ? right.InverseTransformPoint(gripAnchor.position) : new Vector3(-.035f, 0, .01f));
            var direction = skin.transform.forward;
            Socket.rotation = Quaternion.LookRotation(skin.transform.up, direction);
            Katana = Anchor("Katana do Mikhail", Socket, new Vector3(0, .10f, 0));
            if (weapon)
            {
                var replica = Instantiate(weapon, Katana, false);
                foreach (var renderer in replica.GetComponentsInChildren<Renderer>())
                    if (renderer.name.IndexOf("Scabbard", StringComparison.OrdinalIgnoreCase) >= 0)
                        renderer.enabled = false;
            }
            else
            {
                Piece("Aço curvo", PrimitiveType.Cube, Katana, new Vector3(0, .40f, 0),
                    new Vector3(.031f, .8f, .007f), steel);
                Piece("Guarda da katana", PrimitiveType.Cylinder, Katana, Vector3.zero,
                    new Vector3(.081f, .007f, .081f), steel);
                Piece("Empunhadura", PrimitiveType.Cylinder, Katana, new Vector3(0, -.105f, 0),
                    new Vector3(.037f, .106f, .031f), grip);
            }
            Animator.applyRootMotion = false;
            Animator.cullingMode = AnimatorCullingMode.AlwaysAnimate;
            Animator.runtimeAnimatorController = controller;
        }

        private static string HumanName(string name) =>
            name == "Hand_R" ? "RightHand" : name == "Hand_L" ? "LeftHand" : name;

        private static string MappingName(string name)
        {
            int index = Array.IndexOf(HumanTrait.BoneName, HumanName(name));
            if (index >= 0) return HumanTrait.BoneName[index];
            if (Enum.TryParse(HumanName(name), out HumanBodyBones bone)) return HumanTrait.BoneName[(int)bone];
            return HumanName(name);
        }

        private static Transform Bone(string name, Dictionary<string, Transform> bones, Transform root)
        {
            switch (name)
            {
                case "Hips": return Anchor(name, root, new Vector3(0, .92f, 0));
                case "Spine": return Anchor(name, bones["Hips"], new Vector3(0, .14f, 0));
                case "Chest": return Anchor(name, bones["Spine"], new Vector3(0, .20f, 0));
                case "UpperChest": return Anchor(name, bones["Chest"], new Vector3(0, .11f, 0));
                case "Neck": return Anchor(name, bones["UpperChest"], new Vector3(0, .10f, 0));
                case "Head": return Anchor(name, bones["Neck"], new Vector3(0, .11f, 0));
            }
            bool left = name == "Hand_L" || name.StartsWith("Left", StringComparison.Ordinal);
            string side = left ? "Left" : "Right";
            float sign = left ? -.1f : .1f;
            var hand = left ? "Hand_L" : "Hand_R";
            string part = name == hand ? "Hand" : name.Substring(side.Length);
            switch (part)
            {
                case "Eye": return Anchor(name, bones["Head"], new Vector3(sign * .37f, .072f, .072f));
                case "Shoulder": return Anchor(name, bones["UpperChest"], new Vector3(sign, .025f, 0));
                case "UpperArm": return Anchor(name, bones[side + "Shoulder"], new Vector3(sign * .9f, 0, 0));
                case "LowerArm": return Anchor(name, bones[side + "UpperArm"], new Vector3(sign * 2.7f, 0, 0));
                case "Hand": return Anchor(name, bones[side + "LowerArm"], new Vector3(sign * 2.55f, 0, 0));
                case "UpperLeg": return Anchor(name, bones["Hips"], new Vector3(sign, 0, 0));
                case "LowerLeg": return Anchor(name, bones[side + "UpperLeg"], new Vector3(0, -.41f, .015f));
                case "Foot": return Anchor(name, bones[side + "LowerLeg"], new Vector3(0, -.40f, -.015f));
                case "Toes": return Anchor(name, bones[side + "Foot"], new Vector3(0, -.065f, .13f));
            }

            if (part.EndsWith("Proximal", StringComparison.Ordinal))
            {
                int index = Array.IndexOf(new[] { "Thumb", "Index", "Middle", "Ring", "Little" },
                    part.Substring(0, part.Length - "Proximal".Length));
                return Anchor(name, bones[hand], new Vector3(sign * (.54f + index * .035f), 0, .039f - index * .019f));
            }
            bool middle = part.EndsWith("Intermediate", StringComparison.Ordinal);
            string finger = name.Substring(0, name.Length - (middle ? "Intermediate".Length : "Distal".Length));
            return Anchor(name, bones[finger + (middle ? "Proximal" : "Intermediate")],
                new Vector3(sign * (middle ? .35f : .24f), 0, 0));
        }

        private static void MakeProxy(Dictionary<string, Transform> bones, Material cloth, Material steel)
        {
            Piece("Colete", PrimitiveType.Capsule, bones["Chest"], new Vector3(0, -.10f, 0),
                new Vector3(.38f, .29f, .25f), cloth);
            Piece("Cinto", PrimitiveType.Cube, bones["Hips"], new Vector3(0, .07f, 0),
                new Vector3(.31f, .085f, .22f), steel);
            Piece("Cabeça", PrimitiveType.Sphere, bones["Head"], new Vector3(0, .06f, 0),
                new Vector3(.20f, .24f, .20f), steel);
            foreach (string side in new[] { "Left", "Right" })
            {
                float sign = side == "Left" ? -1 : 1;
                foreach (string arm in new[] { "UpperArm", "LowerArm" })
                {
                    var piece = Piece(arm, PrimitiveType.Capsule, bones[side + arm],
                        new Vector3(sign * .128f, 0, 0), new Vector3(.117f, .147f, .12f), cloth);
                    piece.transform.localRotation = Quaternion.Euler(0, 0, 90);
                }
                foreach (string leg in new[] { "UpperLeg", "LowerLeg" })
                    Piece(leg, PrimitiveType.Capsule, bones[side + leg], new Vector3(0, -.20f, 0),
                        new Vector3(.155f, .22f, .145f), cloth);
                Piece("Bota", PrimitiveType.Cube, bones[side + "Foot"], new Vector3(0, -.055f, .06f),
                    new Vector3(.14f, .105f, .25f), steel);
            }
        }

        internal static Transform Anchor(string name, Transform parent, Vector3 localPosition)
        {
            var anchor = new GameObject(name).transform;
            anchor.SetParent(parent, false);
            anchor.localPosition = localPosition;
            return anchor;
        }

        internal static GameObject Piece(string name, PrimitiveType type, Transform parent, Vector3 position,
            Vector3 size, Material material, bool solid = false)
        {
            var obj = GameObject.CreatePrimitive(type);
            obj.name = name;
            obj.transform.SetParent(parent, false);
            obj.transform.localPosition = position;
            obj.transform.localScale = size;
            obj.GetComponent<Renderer>().sharedMaterial = material;
            if (!solid) obj.GetComponent<Collider>().enabled = false;
            return obj;
        }

        private void OnDestroy()
        {
            if (generatedAvatar) Destroy(generatedAvatar);
        }
    }
}
