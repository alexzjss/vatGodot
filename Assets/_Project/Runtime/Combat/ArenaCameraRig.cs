using UnityEngine;

namespace VAT.Runtime.Combat
{
    [RequireComponent(typeof(Camera))]
    public sealed class ArenaCameraRig : MonoBehaviour
    {
        [SerializeField] private FighterController fighter;
        [SerializeField] private Transform target;
        [SerializeField, Min(1)] private float distance = 6;
        [SerializeField, Min(0)] private float height = 3;
        [SerializeField, Min(1)] private float smoothing = 10;
        [SerializeField, Range(20, 100)] private float arenaFov = 58;
        [SerializeField, Range(20, 100)] private float ultimateFov = 37;

        private Camera view;
        private Vector3 axis = Vector3.forward;
        private bool framed;
        private bool skipCloseUp;
        private float focusHeight = 0.45f;

        private void Awake() => view = GetComponent<Camera>();

        public void SetTargets(FighterController player, Transform lockTarget, float actorFocusHeight = 0.45f)
        {
            fighter = player;
            target = lockTarget;
            focusHeight = actorFocusHeight;
            framed = false;
        }

        public void SkipUltimateCloseUp() => skipCloseUp = true;

        private void LateUpdate()
        {
            if (fighter == null) return;
            var source = fighter.transform;
            var separation = target == null ? source.forward : target.position - source.position;
            var flat = Vector3.ProjectOnPlane(separation, Vector3.up);
            if (flat.sqrMagnitude > 0.001f) axis = flat.normalized;

            if (!fighter.IsInUltimate) skipCloseUp = false;
            bool close = fighter.IsInUltimate && !skipCloseUp;
            var chest = source.position + Vector3.up * focusHeight;
            var focus = close || target == null ? chest :
                Vector3.Lerp(chest, target.position + Vector3.up * (focusHeight + 0.10f), 0.4f);
            var right = Vector3.Cross(Vector3.up, axis);
            var position = close
                ? chest + axis * 2.2f + right * 1.2f + Vector3.up * 0.35f
                : focus - axis * (distance + Mathf.Min(flat.magnitude * 0.25f, 3f)) + right * 0.8f + Vector3.up * height;

            var blend = framed ? 1 - Mathf.Exp(-smoothing * Time.deltaTime) : 1;
            var point = Vector3.Lerp(transform.position, position, blend);
            var look = Quaternion.LookRotation(focus - point, Vector3.up);
            transform.SetPositionAndRotation(point, Quaternion.Slerp(transform.rotation, look, blend));
            view.fieldOfView = Mathf.Lerp(view.fieldOfView, close ? ultimateFov : arenaFov, blend);
            framed = true;
        }
    }
}
