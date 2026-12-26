using System;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Rigging;
using Numerics = System.Numerics;

namespace VAT.Runtime.Rigging
{
    public static class RigBones
    {
        public const string EquipmentPrefix = "Equip_";

        /// <summary>Ossos canônicos do personagem: mapeamento do Avatar Humanoid e, na falta dele, o nome.</summary>
        public static Dictionary<string, Transform> Collect(Transform root)
        {
            var bones = new Dictionary<string, Transform>(StringComparer.Ordinal);
            var animator = root.GetComponentInChildren<Animator>();
            if (animator != null && animator.avatar != null && animator.isHuman)
            {
                foreach (var bone in HumanoidSkeletonSpec.Bones)
                {
                    var human = HumanoidSkeletonSpec.UnityHumanName(bone.Name);
                    if (human == null || !Enum.TryParse(human.Replace(" ", ""), out HumanBodyBones id)) continue;
                    var transform = animator.GetBoneTransform(id);
                    if (transform != null) bones[bone.Name] = transform;
                }
            }

            foreach (var transform in root.GetComponentsInChildren<Transform>(true))
            {
                if (IsEquipment(transform, root)) continue;
                var name = HumanoidSkeletonSpec.ResolveBoneName(transform.name);
                if (name != null && !bones.ContainsKey(name)) bones.Add(name, transform);
            }
            return bones;
        }

        public static bool IsEquipment(Transform transform, Transform root)
        {
            for (; transform != null && transform != root; transform = transform.parent)
                if (transform.name.StartsWith(EquipmentPrefix, StringComparison.Ordinal)) return true;
            return false;
        }

        public static Vector3 RootPosition(Transform root, Transform transform) =>
            root.InverseTransformPoint(transform.position);

        public static Quaternion RootRotation(Transform root, Transform transform) =>
            Quaternion.Inverse(root.rotation) * transform.rotation;

        public static Numerics.Vector3 ToCore(Vector3 v) => new Numerics.Vector3(v.x, v.y, v.z);
        public static Vector3 ToUnity(Numerics.Vector3 v) => new Vector3(v.X, v.Y, v.Z);
        public static Numerics.Quaternion ToCore(Quaternion q) => new Numerics.Quaternion(q.x, q.y, q.z, q.w);
        public static Quaternion ToUnity(Numerics.Quaternion q) => new Quaternion(q.X, q.Y, q.Z, q.W);
    }
}
