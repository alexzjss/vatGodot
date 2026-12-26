using System;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Rigging;

namespace VAT.Runtime.Rigging
{
    /// <summary>
    /// Depois da animação, detecta e limita rotações anatomicamente impossíveis. Vai na raiz do modelo
    /// (+Z frente), e deve despertar com o personagem em pose de bind (T ou A-pose).
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class JointConstraintEnforcer : MonoBehaviour
    {
        private sealed class Joint
        {
            public string Name;
            public Transform Transform;
            public Quaternion ParentReference;
            public Quaternion LocalReference;

            public Quaternion Delta => ParentReference * (Transform.localRotation * Quaternion.Inverse(LocalReference)) *
                Quaternion.Inverse(ParentReference);

            public void Apply(Quaternion delta) =>
                Transform.localRotation = Quaternion.Inverse(ParentReference) * delta * ParentReference * LocalReference;
        }

        [SerializeField] private bool enforce = true;

        private readonly List<Joint> _joints = new List<Joint>();
        private readonly Dictionary<string, Joint> _byName = new Dictionary<string, Joint>(StringComparer.Ordinal);
        private readonly List<string> _violations = new List<string>();

        /// <summary>Articulações fora do limite no último quadro avaliado.</summary>
        public IReadOnlyList<string> Violations => _violations;

        private void Awake() => CaptureReference();

        private void LateUpdate() => Evaluate();

        /// <summary>Grava a T-pose de referência a partir da pose atual; braços e pernas em A-pose são alinhados.</summary>
        public void CaptureReference()
        {
            _joints.Clear();
            _byName.Clear();
            var bones = RigBones.Collect(transform);
            // Quanto cada osso girou ao ser levado da pose de bind para a T-pose.
            var corrections = new Dictionary<Transform, Quaternion>();

            Quaternion Correction(Transform node)
            {
                for (; node != null && node != transform; node = node.parent)
                    if (corrections.TryGetValue(node, out var correction)) return correction;
                return Quaternion.identity;
            }

            foreach (var definition in HumanoidSkeletonSpec.Bones)
            {
                if (!bones.TryGetValue(definition.Name, out var bone) || bone == transform) continue;
                var inherited = Correction(bone.parent);
                var correction = inherited;
                if (IsLimbSegment(definition.Name) && definition.PrimaryChild != null &&
                    bones.TryGetValue(definition.PrimaryChild, out var child))
                {
                    var current = inherited * (RigBones.RootPosition(transform, child) -
                        RigBones.RootPosition(transform, bone));
                    var canonical = RigBones.ToUnity(AnatomicalJointLimits.Frame(definition.Name).Direction);
                    correction = Quaternion.FromToRotation(current, canonical) * inherited;
                }
                corrections[bone] = correction;

                if (!AnatomicalJointLimits.TryGet(definition.Name, out _)) continue;
                var parentReference = Correction(bone.parent) * RigBones.RootRotation(transform, bone.parent);
                var reference = correction * RigBones.RootRotation(transform, bone);
                // Falanges distais não têm filho: seguem a correção do pai.
                var joint = new Joint
                {
                    Name = definition.Name,
                    Transform = bone,
                    ParentReference = parentReference,
                    LocalReference = Quaternion.Inverse(parentReference) * reference,
                };
                _joints.Add(joint);
                _byName.Add(joint.Name, joint);
            }
        }

        public void Evaluate()
        {
            _violations.Clear();
            TransferWristTwist("L");
            TransferWristTwist("R");
            foreach (var joint in _joints)
            {
                if (!AnatomicalJointLimits.ClampRotation(joint.Name, RigBones.ToCore(joint.Delta), out var clamped))
                    continue;
                if (!_violations.Contains(joint.Name)) _violations.Add(joint.Name);
                if (enforce) joint.Apply(RigBones.ToUnity(clamped));
            }
        }

        private void TransferWristTwist(string side)
        {
            if (!_byName.TryGetValue("LowerArm_" + side, out var lower) ||
                !_byName.TryGetValue("Hand_" + side, out var hand))
                return;
            var handDelta = RigBones.ToCore(hand.Delta);
            if (!AnatomicalJointLimits.IsFinite(handDelta) ||
                Math.Abs(AnatomicalJointLimits.Decompose(hand.Name, handDelta).Roll) <= .05f)
                return;
            _violations.Add(hand.Name);
            if (!enforce) return;
            var lowerDelta = RigBones.ToCore(lower.Delta);
            AnatomicalJointLimits.TransferHandTwist(side, ref lowerDelta, ref handDelta);
            lower.Apply(RigBones.ToUnity(lowerDelta));
            hand.Apply(RigBones.ToUnity(handDelta));
        }

        private static bool IsLimbSegment(string bone) =>
            !bone.StartsWith("Shoulder", StringComparison.Ordinal) && !bone.StartsWith("Foot", StringComparison.Ordinal) &&
            (bone.EndsWith("_L", StringComparison.Ordinal) || bone.EndsWith("_R", StringComparison.Ordinal));
    }
}
