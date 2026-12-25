using UnityEngine;
using UnityEngine.InputSystem;

namespace VAT.Runtime.World
{
    public sealed class WorldFollowCamera : MonoBehaviour
    {
        [SerializeField] private Transform target;
        [SerializeField] private Vector3 offset = new Vector3(0, 2.5f, -9);
        [SerializeField] private float yaw;
        [SerializeField] private float pitch;
        private Camera view;

        public void Configure(Transform player) => target = player;
        public void SetHeading(float heading) => yaw = heading;
        private void Awake() => view = GetComponent<Camera>();

        private void LateUpdate()
        {
            if (!target || (view && !view.enabled)) return;
            var mouse = Mouse.current;
            if (mouse != null && mouse.rightButton.isPressed)
            {
                var movement = mouse.delta.ReadValue();
                yaw = Mathf.Repeat(yaw + movement.x * .18f, 360);
                pitch = Mathf.Clamp(pitch - movement.y * .13f, -22, 48);
            }
            var focus = target.position + Vector3.up * 1.4f;
            var desired = focus + Quaternion.Euler(pitch, yaw, 0) * offset;
            if (Physics.Linecast(focus, desired, out var hit, Physics.DefaultRaycastLayers, QueryTriggerInteraction.Ignore))
                desired = hit.point + hit.normal * .2f;
            var look = focus - desired;
            var cameraForward = look + Vector3.up * (look.magnitude * .29f);
            if (cameraForward.sqrMagnitude > .001f)
                transform.SetPositionAndRotation(desired, Quaternion.LookRotation(cameraForward));
        }
    }
}
