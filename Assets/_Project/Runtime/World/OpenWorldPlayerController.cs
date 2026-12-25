using System;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.World;

namespace VAT.Runtime.World
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(CharacterController))]
    public sealed class OpenWorldPlayerController : MonoBehaviour
    {
        [SerializeField] private Transform cameraReference;
        [SerializeField] private LayerMask deepWaterLayers;
        [SerializeField, Min(0)] private float horseSpeed = 15.5f;
        [SerializeField, Min(0)] private float swimSpeed = 2.4f;
        [SerializeField] private bool readPlayerInput = true;

        private readonly HashSet<Collider> waterVolumes = new HashSet<Collider>();
        private CharacterController body;
        private Vector2 movement;
        private bool sprint;
        private float verticalSpeed;
        private WorldStreamingManager world;
        private WorldPoi nearbyPoi;
        private WorldDungeon nearbyDungeon;
        private bool mapOpen;
        private bool inTerrainWater;
        private bool usingDefaultDungeon;
        private string notice;
        private float noticeUntil;

        public OpenWorldState State { get; } = new OpenWorldState();
        public TacticalMapModel Map { get; } = new TacticalMapModel();
        public bool CanAttack => State.CanAttack;
        internal bool IsMapOpen => mapOpen;
        public event Action<string> HeroChanged;
        public event Action<WorldPoi> Rested;
        public event Action<WorldPoi> SecretExamined;
        public event Action<string> ChapterRequested;
        public event Action<WorldDungeon> DungeonEntered;

        private void Awake() => body = GetComponent<CharacterController>();
        public void SetCamera(Transform view) => cameraReference = view;
        internal void AttachWorld(WorldStreamingManager manager)
        {
            world = manager;
            Map.Populate(manager.Database);
            Map.SetFocus(transform.position.x, transform.position.z);
        }

        internal void SetMapOpen(bool value)
        {
            mapOpen = value;
            if (value) SetMove(Vector2.zero, false);
        }

        public bool TrySwitchHero(string id)
        {
            var previous = State.ActiveHeroId;
            if (!State.TrySwitchHero(id)) return false;
            if (id != previous) HeroChanged?.Invoke(id);
            return true;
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
            Teleport(destination.position, destination.rotation);
            return true;
        }

        public bool TryFastTravel(string id)
        {
            if (world == null || id == null || !world.Database.PointsOfInterest.TryGetValue(id, out var poi) ||
                !State.TryFastTravel(id)) return false;
            var location = world.GroundPosition(poi.Point);
            Teleport(location + Vector3.up * .2f, transform.rotation);
            return true;
        }

        private void Teleport(Vector3 position, Quaternion rotation)
        {
            var wasEnabled = body.enabled;
            body.enabled = false;
            transform.SetPositionAndRotation(position, rotation);
            body.enabled = wasEnabled;
            waterVolumes.Clear();
            inTerrainWater = false;
            State.SetDeepWater(false);
            verticalSpeed = 0;
            world?.Refresh(position);
            Map.UpdatePlayer(WorldStreamingManager.ToCore(position), transform.eulerAngles.y);
        }

        private void Update()
        {
            var keyboard = readPlayerInput && !mapOpen ? Keyboard.current : null;
            if (usingDefaultDungeon && State.ActiveDungeon != null)
            {
                if (keyboard?.eKey.wasPressedThisFrame == true) Interact();
                return;
            }
            usingDefaultDungeon = false;
            UpdateTerrainWater();
            if (keyboard != null)
            {
                SetMove(new Vector2(Axis(keyboard.dKey.isPressed, keyboard.aKey.isPressed),
                    Axis(keyboard.wKey.isPressed, keyboard.sKey.isPressed)), keyboard.leftShiftKey.isPressed);
                if (keyboard.digit1Key.wasPressedThisFrame) TrySwitchHero("shinkai");
                if (keyboard.digit2Key.wasPressedThisFrame) TrySwitchHero("thomas");
                if (keyboard.digit3Key.wasPressedThisFrame) TrySwitchHero("mikhail");
                if (keyboard.hKey.wasPressedThisFrame)
                {
                    if (State.Mode == TravelMode.Horse) Dismount();
                    else if (body.isGrounded) TryMount();
                }
                if (keyboard.spaceKey.wasPressedThisFrame)
                {
                    if (State.Mode == TravelMode.Glide) State.TrySetTravelMode(TravelMode.Trot);
                    else if (!body.isGrounded) State.TrySetTravelMode(TravelMode.Glide);
                    else if (!State.InDeepWater) verticalSpeed = 5;
                }
                if (keyboard.eKey.wasPressedThisFrame) Interact();
            }
            if (usingDefaultDungeon) return;

            var windCurrent = UpdateNearby();
            if (body.isGrounded && State.Mode == TravelMode.Glide) State.TrySetTravelMode(TravelMode.Trot);

            if (State.Mode == TravelMode.Trot || State.Mode == TravelMode.Sprint)
                State.TrySetTravelMode(sprint && !State.StaminaExhausted ? TravelMode.Sprint : TravelMode.Trot);

            var forward = cameraReference == null ? Vector3.forward :
                Vector3.ProjectOnPlane(cameraReference.forward, Vector3.up).normalized;
            if (forward.sqrMagnitude < 0.001f) forward = Vector3.forward;
            var direction = Vector3.Cross(Vector3.up, forward) * movement.x + forward * movement.y;
            var climbHeld = keyboard != null && keyboard.leftCtrlKey.isPressed && State.Mode != TravelMode.Glide && State.Mode != TravelMode.Horse;
            if (climbHeld && direction.sqrMagnitude > .001f &&
                Physics.Raycast(transform.position + Vector3.up * (State.Mode == TravelMode.Climb ? .15f : .55f),
                    direction.normalized, out var wall, body.radius + .55f,
                    Physics.DefaultRaycastLayers, QueryTriggerInteraction.Ignore) &&
                wall.collider != body && wall.normal.y >= -.1f && wall.normal.y < .64f && State.TrySetTravelMode(TravelMode.Climb))
            {
                direction = -Vector3.ProjectOnPlane(wall.normal, Vector3.up).normalized * .3f;
            }
            else if (State.Mode == TravelMode.Climb)
            {
                verticalSpeed = climbHeld ? OpenWorldState.ClimbSpeed : 0;
                State.TrySetTravelMode(TravelMode.Trot);
            }

            float speed;
            switch (State.Mode)
            {
                case TravelMode.Sprint: speed = OpenWorldState.SprintSpeed; break;
                case TravelMode.Horse: speed = horseSpeed; break;
                case TravelMode.Swim: speed = sprint && !State.StaminaExhausted ? swimSpeed * 1.5f : swimSpeed; break;
                case TravelMode.Glide: speed = OpenWorldState.GlideSpeed; break;
                case TravelMode.Climb: speed = OpenWorldState.ClimbSpeed; break;
                default: speed = OpenWorldState.TrotSpeed; break;
            }

            if (State.InDeepWater)
                verticalSpeed = inTerrainWater ? Mathf.Clamp((WorldDatabase.WaterLevel - .9f - transform.position.y) * 5, -4, 4) : 0;
            else if (State.Mode == TravelMode.Glide) verticalSpeed = windCurrent ? 5 : -2.3f;
            else if (State.Mode == TravelMode.Climb) verticalSpeed = OpenWorldState.ClimbSpeed;
            else
            {
                if (body.isGrounded && verticalSpeed < 0) verticalSpeed = -2;
                verticalSpeed += Physics.gravity.y * Time.deltaTime;
            }

            if (body.enabled) body.Move((direction * speed + Vector3.up * verticalSpeed) * Time.deltaTime);
            var climbing = State.Mode == TravelMode.Climb;
            State.UpdateStamina(Time.deltaTime, direction.sqrMagnitude > .001f, windCurrent, body.isGrounded);
            if (climbing && State.Mode != TravelMode.Climb) verticalSpeed = 0;
            if (direction.sqrMagnitude > 0.001f) transform.rotation = Quaternion.LookRotation(direction);
            var position = transform.position;
            Map.UpdatePlayer(WorldStreamingManager.ToCore(position), transform.eulerAngles.y);
        }

        private void UpdateTerrainWater()
        {
            var position = transform.position;
            var depth = world?.Database.WaterDepth(position.x, position.z) ?? 0;
            inTerrainWater = depth > (inTerrainWater ? 1f : 1.15f) &&
                position.y <= WorldDatabase.WaterLevel - .8f;
            State.SetDeepWater(inTerrainWater || waterVolumes.Count > 0);
        }

        private bool UpdateNearby()
        {
            nearbyPoi = null; nearbyDungeon = null;
            if (world == null || State.ActiveDungeon != null) return false;
            var best = 5f;
            var current = false;
            foreach (var item in world.Database.PointsOfInterest.Values)
            {
                if (!world.IsPoiActive(item.Id)) continue;
                if (item.Kind == WorldPoiKind.WindCurrent)
                {
                    var windDelta = WorldStreamingManager.ToUnity(item.Position) - transform.position;
                    current |= new Vector2(windDelta.x, windDelta.z).sqrMagnitude <= item.Radius * item.Radius && Mathf.Abs(windDelta.y) <= 80;
                    continue;
                }
                if ((item.NightOnly && !IsNight) ||
                    (item.Kind == WorldPoiKind.IronCrow && State.HasCollectedIronCrow(item.Id)) ||
                    (item.Kind == WorldPoiKind.Secret && State.HasSolvedSecret(item.Id))) continue;
                var delta = world.GroundPosition(item.Point) - transform.position;
                var distance = delta.magnitude;
                if (item.Kind == WorldPoiKind.IronCrow && Mathf.Abs(delta.y) <= 6) distance = new Vector2(delta.x, delta.z).magnitude;
                if (distance >= best) continue;
                best = distance; nearbyPoi = item;
            }
            foreach (var item in world.Database.Dungeons.Values)
            {
                var distance = Vector3.Distance(transform.position, world.GroundPosition(item.Entrance));
                if (distance >= best || (item.RequiredSecret != null && !State.HasSolvedSecret(item.RequiredSecret))) continue;
                best = distance; nearbyDungeon = item;
            }
            return current;
        }

        private bool IsNight => world?.Clock.Phase == WorldPhase.Night;

        public bool TrySolveNearbySecret(string interaction)
        {
            UpdateNearby();
            return nearbyDungeon == null && TrySolveSecret(nearbyPoi, interaction);
        }

        private bool TrySolveSecret(WorldPoi poi, string interaction)
        {
            if (!State.TrySolveSecret(poi, interaction, IsNight)) return false;
            ShowNotice("Segredo descoberto: " + poi.Name);
            return true;
        }

        public bool Interact()
        {
            if (usingDefaultDungeon && State.ActiveDungeon != null)
            {
                if (!State.TryLeaveDungeon()) return false;
                usingDefaultDungeon = false;
                return true;
            }
            UpdateNearby();
            if (State.InCombat || State.InDeepWater) return false;
            if (nearbyDungeon != null)
            {
                var dungeon = nearbyDungeon;
                if (!State.TryEnterDungeon(dungeon))
                {
                    ShowNotice("A passagem não está disponível.");
                    return false;
                }
                var handler = DungeonEntered;
                if (handler != null) handler(dungeon);
                else
                {
                    foreach (var room in dungeon.Rooms.Values.OrderByDescending(room => room.Center.Z))
                        if (State.TryEnterDungeonRoom(room.Id)) break;
                    usingDefaultDungeon = true;
                    verticalSpeed = 0;
                }
                return true;
            }
            if (nearbyPoi == null) return false;
            var poi = nearbyPoi;
            switch (poi.Kind)
            {
                case WorldPoiKind.Camp:
                case WorldPoiKind.Inn:
                    if (!(poi.Kind == WorldPoiKind.Inn ? State.TryRestAtInn(poi) : State.TryRestAtCamp(poi.Id))) return false;
                    Rested?.Invoke(poi);
                    if (poi.Kind == WorldPoiKind.Camp)
                    {
                        var waypoint = world.Database.PointsOfInterest.Values.FirstOrDefault(item =>
                            item.Kind == WorldPoiKind.Waypoint && item.Position == poi.Position &&
                            (!item.NightOnly || IsNight) && !State.IsTravelUnlocked(item.Id));
                        if (waypoint != null && State.TryActivateDiscovery(waypoint))
                        {
                            ShowNotice("Marco ativado: " + waypoint.Name);
                            return true;
                        }
                    }
                    break;
                case WorldPoiKind.Waypoint:
                case WorldPoiKind.Viewpoint:
                case WorldPoiKind.Resonance: State.TryActivateDiscovery(poi); break;
                case WorldPoiKind.IronCrow:
                    if (!State.TryCollectIronCrow(poi, IsNight)) return false;
                    ShowNotice("Corvos de ferro: " + State.IronCrowCount);
                    return true;
                case WorldPoiKind.Mission: ChapterRequested?.Invoke(poi.Interaction); break;
                case WorldPoiKind.Secret:
                    var handler = SecretExamined;
                    handler?.Invoke(poi);
                    if ((handler == null || poi.Interaction == "cut") && TrySolveSecret(poi, poi.Interaction))
                        return true;
                    break;
            }
            ShowNotice(State.ReadSignpost(poi) ?? poi.Description);
            return true;
        }

        private void ShowNotice(string value)
        {
            notice = value;
            noticeUntil = Time.unscaledTime + 5;
        }

        private void OnGUI()
        {
            if (mapOpen || world == null) return;
            if (usingDefaultDungeon && State.ActiveDungeon != null)
            {
                GUI.Box(new Rect(16, Screen.height - 62, 390, 36), State.ActiveDungeon.Name + "   •   E para sair");
                return;
            }
            if (Time.unscaledTime < noticeUntil)
                GUI.Box(new Rect(16, Screen.height - 80, Mathf.Min(730, Screen.width - 32), 54), notice);
            else if (nearbyDungeon != null || nearbyPoi != null)
                GUI.Box(new Rect(16, Screen.height - 62, 390, 36), "E  •  " + (nearbyDungeon?.Name ?? nearbyPoi.Name));
        }

        private void OnTriggerEnter(Collider other)
        {
            if ((deepWaterLayers.value & (1 << other.gameObject.layer)) == 0) return;
            waterVolumes.Add(other);
            State.SetDeepWater(true);
        }

        private void OnTriggerExit(Collider other)
        {
            if (waterVolumes.Remove(other) && waterVolumes.Count == 0 && !inTerrainWater) State.SetDeepWater(false);
        }

        private void OnDisable()
        {
            waterVolumes.Clear();
            inTerrainWater = false;
            State.SetDeepWater(false);
        }

        private static float Axis(bool positive, bool negative) => (positive ? 1 : 0) - (negative ? 1 : 0);
    }
}
