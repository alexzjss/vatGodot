using UnityEngine;
using VAT.Core.Audio;
using VAT.Core.World;
using VAT.Runtime.World;

namespace VAT.Runtime.Audio
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(CharacterController))]
    public sealed class FootstepSfx : MonoBehaviour
    {
        private readonly FootstepTracker tracker = new FootstepTracker();
        private CharacterController body;
        private OpenWorldPlayerController world;
        private Vector3 last;

        private void Awake()
        {
            body = GetComponent<CharacterController>();
            world = GetComponent<OpenWorldPlayerController>();
        }

        private void OnEnable() => last = transform.position;

        private void LateUpdate()
        {
            var moved = transform.position - last;
            last = transform.position;
            moved.y = 0;
            bool swimming = world != null && world.State.Mode == TravelMode.Swim;
            if (!tracker.Move(moved.magnitude, Time.deltaTime, swimming || body.isGrounded)) return;
            if (AudioManager.Instance != null)
                AudioManager.Instance.Play(swimming ? "foley.step.water" : "foley.step", transform.position);
        }
    }
}
