using UnityEngine;

namespace VAT.Runtime.World
{
    public sealed class WorldFollowCamera : MonoBehaviour
    {
        [SerializeField] private Transform target;
        [SerializeField] private Vector3 offset = new Vector3(0, 5.5f, -9);

        public void Configure(Transform player) => target = player;

        private void LateUpdate()
        {
            if (!target) return;
            var focus = target.position + Vector3.up * 1.4f;
            var desired = focus + offset;
            if (Physics.Linecast(focus, desired, out var hit, Physics.DefaultRaycastLayers, QueryTriggerInteraction.Ignore))
                desired = hit.point + hit.normal * .2f;
            transform.SetPositionAndRotation(desired, Quaternion.LookRotation(focus - desired));
        }
    }
}
