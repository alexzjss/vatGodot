using System.Collections.Generic;
using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.World;
using VAT.Runtime.Animation;

namespace VAT.Runtime.World
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(CharacterController))]
    public sealed class OpenWorldPlayerController : MonoBehaviour
    {
        [SerializeField] private Transform cameraReference;
        [SerializeField] private FighterAnimatorDriver animationDriver;
        [SerializeField] private LayerMask deepWaterLayers;
        [SerializeField, Min(0)] private float horseSpeed = 12;
        [SerializeField, Min(0)] private float swimSpeed = 3;
        [SerializeField] private bool readPlayerInput = true;

        private readonly HashSet<Collider> waterVolumes = new HashSet<Collider>();
        private CharacterController body;
        private Vector2 movement;
        private bool sprint;
        private float verticalSpeed;

        public OpenWorldState State { get; } = new OpenWorldState();
        public TacticalMapModel Map { get; } = new TacticalMapModel();
        public bool CanAttack => State.CanAttack;

        private void Awake()
        {
            body = GetComponent<CharacterController>();
            if (animationDriver == null) animationDriver = GetComponentInChildren<FighterAnimatorDriver>(true);
        }

        public void SetMove(Vector2 input, bool sprintHeld)
        {
            movement = Vector2.ClampMagnitude(input, 1);
            sprint = sprintHeld;
        }

        public bool TryMount() => State.TrySetTravelMode(TravelMode.Horse);

        public void Dismount()
        {
            if (State.Mode == TravelMode.Horse) State.TrySetTravelMode(TravelMode.Trot);
        }

        public void SetInCombat(bool value) => State.SetInCombat(value);

        public bool TryRestAtCamp(string campId) => State.TryRestAtCamp(campId);

        public bool TryFastTravel(string campId, Transform destination)
        {
            if (destination == null || !State.TryFastTravel(campId)) return false;
            var wasEnabled = body.enabled;
            body.enabled = false;
            transform.SetPositionAndRotation(destination.position, destination.rotation);
            body.enabled = wasEnabled;
            verticalSpeed = 0;
            return true;
        }

        private void Update()
        {
            var keyboard = readPlayerInput ? Keyboard.current : null;
            if (keyboard != null)
                SetMove(new Vector2(Axis(keyboard.dKey.isPressed, keyboard.aKey.isPressed),
                    Axis(keyboard.wKey.isPressed, keyboard.sKey.isPressed)), keyboard.leftShiftKey.isPressed);

            if (State.Mode == TravelMode.Trot || State.Mode == TravelMode.Sprint)
                State.TrySetTravelMode(sprint ? TravelMode.Sprint : TravelMode.Trot);

            var forward = cameraReference == null ? Vector3.forward :
                Vector3.ProjectOnPlane(cameraReference.forward, Vector3.up).normalized;
            if (forward.sqrMagnitude < 0.001f) forward = Vector3.forward;
            var direction = Vector3.Cross(Vector3.up, forward) * movement.x + forward * movement.y;

            float speed;
            switch (State.Mode)
            {
                case TravelMode.Sprint: speed = OpenWorldState.SprintSpeed; break;
                case TravelMode.Horse: speed = horseSpeed * (sprint ? 1f : .6f); break;
                case TravelMode.Swim: speed = swimSpeed * (sprint ? 1f : .6f); break;
                default: speed = OpenWorldState.TrotSpeed; break;
            }

            if (State.InDeepWater) verticalSpeed = 0;
            else
            {
                if (body.isGrounded && verticalSpeed < 0) verticalSpeed = -2;
                verticalSpeed += Physics.gravity.y * Time.deltaTime;
            }

            body.Move((direction * speed + Vector3.up * verticalSpeed) * Time.deltaTime);
            if (direction.sqrMagnitude > 0.001f)
                transform.rotation = Quaternion.RotateTowards(transform.rotation, Quaternion.LookRotation(direction),
                    900f * Time.deltaTime);
            if (animationDriver != null)
            {
                var velocity = transform.InverseTransformDirection(body.velocity);
                float maxPaceSpeed = State.Mode == TravelMode.Swim ? swimSpeed : horseSpeed;
                float pace = maxPaceSpeed > 0 ? new Vector2(velocity.x, velocity.z).magnitude / maxPaceSpeed : 0;
                animationDriver.Sample(velocity, body.isGrounded, verticalSpeed, Time.deltaTime, State.Mode, pace);
            }
            var position = transform.position;
            Map.UpdatePlayer(new System.Numerics.Vector3(position.x, position.y, position.z), transform.eulerAngles.y);
        }

        private void OnTriggerEnter(Collider other)
        {
            if ((deepWaterLayers.value & (1 << other.gameObject.layer)) == 0) return;
            waterVolumes.Add(other);
            State.SetDeepWater(true);
        }

        private void OnTriggerExit(Collider other)
        {
            if (waterVolumes.Remove(other) && waterVolumes.Count == 0) State.SetDeepWater(false);
        }

        private void OnDisable()
        {
            waterVolumes.Clear();
            State.SetDeepWater(false);
        }

        private static float Axis(bool positive, bool negative) => (positive ? 1 : 0) - (negative ? 1 : 0);
    }
}
