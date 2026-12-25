using UnityEngine;
using VAT.Core.Animation;
using Numerics = System.Numerics;

namespace VAT.Runtime.Animation
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(FighterAnimatorDriver))]
    public sealed class FootIKController : MonoBehaviour
    {
        [SerializeField] private LayerMask groundLayers = Physics.DefaultRaycastLayers;
        [SerializeField] private bool usePlantCurves;
        [SerializeField, Min(0)] private float soleHeight = .035f;

        private static readonly int LeftPlant = Animator.StringToHash(HumanoidParameters.LeftPlantName);
        private static readonly int RightPlant = Animator.StringToHash(HumanoidParameters.RightPlantName);

        private sealed class Foot
        {
            public Transform Surface;
            public Vector3 LocalPoint;
            public Vector3 LocalNormal;
            public float Weight;
        }

        private readonly Foot left = new Foot();
        private readonly Foot right = new Foot();
        private Animator animator;
        private FighterAnimatorDriver driver;
        private readonly RaycastHit[] hits = new RaycastHit[12];

        private void Awake()
        {
            animator = GetComponent<Animator>();
            driver = GetComponent<FighterAnimatorDriver>();
        }

        private void OnDisable()
        {
            left.Surface = right.Surface = null;
            left.Weight = right.Weight = 0;
        }

        private void OnAnimatorIK(int layerIndex)
        {
            if (layerIndex != 0 || !driver.IsReady) return;
            Solve(left, AvatarIKGoal.LeftFoot, LeftPlant);
            Solve(right, AvatarIKGoal.RightFoot, RightPlant);
        }

        private void Solve(Foot foot, AvatarIKGoal goal, int plant)
        {
            var animated = animator.GetIKPosition(goal);
            var contact = driver.AllowFootIk
                ? (usePlantCurves ? animator.GetFloat(plant) : (driver.PlanarSpeed < .12f ? 1f : 0f))
                : 0f;
            if (!HumanoidConstraints.KeepFootPlant(foot.Surface != null, contact)) foot.Surface = null;
            if (foot.Surface != null && !HumanoidConstraints.WithinFootReach(ToNumerics(animated),
                ToNumerics(foot.Surface.TransformPoint(foot.LocalPoint)))) foot.Surface = null;

            if (foot.Surface == null && HumanoidConstraints.KeepFootPlant(false, contact) &&
                Probe(animated, out var hit) &&
                HumanoidConstraints.TryFootGoal(ToNumerics(animated), ToNumerics(hit.point),
                    ToNumerics(hit.normal), soleHeight, out var target))
            {
                foot.Surface = hit.transform;
                foot.LocalPoint = hit.transform.InverseTransformPoint(new Vector3(target.X, target.Y, target.Z));
                foot.LocalNormal = hit.transform.InverseTransformDirection(hit.normal);
            }

            foot.Weight = foot.Surface != null ? Mathf.MoveTowards(foot.Weight, contact, Time.deltaTime * 12f) : 0f;
            animator.SetIKPositionWeight(goal, foot.Weight);
            animator.SetIKRotationWeight(goal, foot.Weight);
            if (foot.Surface == null) return;
            var normal = foot.Surface.TransformDirection(foot.LocalNormal);
            var rotation = animator.GetIKRotation(goal);
            animator.SetIKPosition(goal, foot.Surface.TransformPoint(foot.LocalPoint));
            animator.SetIKRotation(goal, Quaternion.FromToRotation(rotation * Vector3.up, normal) * rotation);
        }

        private bool Probe(Vector3 animated, out RaycastHit nearest)
        {
            int count = Physics.RaycastNonAlloc(animated + Vector3.up * .32f, Vector3.down, hits, .65f,
                groundLayers, QueryTriggerInteraction.Ignore);
            var self = animator.GetComponentInParent<CharacterController>();
            nearest = default;
            for (int i = 0; i < count; i++)
            {
                var hit = hits[i];
                if (hit.transform.IsChildOf(self != null ? self.transform : transform)) continue;
                if (nearest.collider == null || hit.distance < nearest.distance) nearest = hit;
            }
            return nearest.collider != null;
        }

        private static Numerics.Vector3 ToNumerics(Vector3 value) => new Numerics.Vector3(value.x, value.y, value.z);
    }
}
