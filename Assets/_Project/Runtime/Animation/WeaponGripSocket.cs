using UnityEngine;
using VAT.Core.Animation;
using Numerics = System.Numerics;

namespace VAT.Runtime.Animation
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(Animator))]
    public sealed class WeaponGripSocket : MonoBehaviour
    {
        [SerializeField] private bool leftHanded;
        [SerializeField] private Transform weapon;
        [SerializeField] private Vector3 positionInHand;
        [SerializeField] private Vector3 rotationInHand;
        [SerializeField] private Vector3 bladeAxis = Vector3.forward;
        [SerializeField] private bool constrainGrip = true;

        private Transform lowerArm;
        private Transform hand;
        private Quaternion neutralGrip;

        private void Awake()
        {
            var animator = GetComponent<Animator>();
            if (animator.avatar == null || !animator.avatar.isValid || !animator.isHuman) return;
            hand = animator.GetBoneTransform(leftHanded ? HumanBodyBones.LeftHand : HumanBodyBones.RightHand);
            lowerArm = animator.GetBoneTransform(leftHanded ? HumanBodyBones.LeftLowerArm : HumanBodyBones.RightLowerArm);
            if (hand == null || lowerArm == null) return;
            neutralGrip = Quaternion.Inverse(lowerArm.rotation) * hand.rotation;
            Equip(weapon);
        }

        public void Equip(Transform item)
        {
            weapon = item;
            if (weapon == null || hand == null) return;
            weapon.SetParent(hand, false);
            weapon.SetLocalPositionAndRotation(positionInHand, Quaternion.Euler(rotationInHand));
        }

        public void Sheathe(Transform socket)
        {
            if (weapon == null || socket == null) return;
            weapon.SetParent(socket, false);
            weapon.SetLocalPositionAndRotation(Vector3.zero, Quaternion.identity);
        }

        private void LateUpdate()
        {
            if (!constrainGrip || hand == null || lowerArm == null || weapon == null || weapon.parent != hand ||
                !weapon.gameObject.activeInHierarchy || bladeAxis.sqrMagnitude < .001f) return;
            var forearm = lowerArm.InverseTransformDirection(hand.position - lowerArm.position);
            if (forearm.sqrMagnitude < .001f) return;
            var requested = Quaternion.Inverse(lowerArm.rotation) * hand.rotation;
            var blade = weapon.localRotation * bladeAxis;
            var limited = HumanoidConstraints.LimitGrip(ToNumerics(neutralGrip), ToNumerics(requested),
                new Numerics.Vector3(blade.x, blade.y, blade.z),
                new Numerics.Vector3(forearm.x, forearm.y, forearm.z));
            hand.rotation = lowerArm.rotation * new Quaternion(limited.X, limited.Y, limited.Z, limited.W);
        }

        private static Numerics.Quaternion ToNumerics(Quaternion value) =>
            new Numerics.Quaternion(value.x, value.y, value.z, value.w);
    }
}
