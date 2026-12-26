using System.Collections.Generic;
using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.Rendering;
using VAT.Core.Combat;

namespace VAT.Runtime.Demo
{
    [DisallowMultipleComponent]
    public sealed class MikhailDemoArenaController : MonoBehaviour
    {
        [SerializeField] private GameObject mikhailModel, katanaModel;
        [SerializeField] private RuntimeAnimatorController animatorController;
        [SerializeField] private Shader celShader, windShader;
        [SerializeField] private Texture2D groundTexture, rockTexture;
        private readonly MikhailDemoSession session = new MikhailDemoSession();
        private readonly List<Material> materials = new List<Material>();
        private CharacterController body;
        private MikhailHumanoidRig rig;
        private MikhailVfxDirector vfx;
        private TrainingDummyController dummy;
        private Camera view;
        private Light sun, fill;
        private Vector3 move, dash, huntingDashStart, cameraFocus;
        private float vertical;
        private ComboInput? buffered;
        private float bufferTime;
        private string currentAnimation;
        private int actionStartedOn;
        private bool ready;
        private GUIStyle tiny, heading, countLabel, floating, right;
        private static readonly Color Ink = new Color(.027f, .05f, .06f, .93f);
        private static readonly Color Silver = new Color(.77f, .95f, .88f);
        private static readonly Key[] SkillKeys = { Key.Digit1, Key.Digit2, Key.Digit3, Key.Digit4, Key.Digit5, Key.Digit6 };
        private static readonly KeyCode[] LegacySkillKeys =
            { KeyCode.Alpha1, KeyCode.Alpha2, KeyCode.Alpha3, KeyCode.Alpha4, KeyCode.Alpha5, KeyCode.Alpha6 };

        public void Configure(GameObject model, GameObject katana, RuntimeAnimatorController controller,
            Shader cel, Shader wind, Texture2D ground, Texture2D rock)
        {
            mikhailModel = model;
            katanaModel = katana;
            animatorController = controller;
            celShader = cel;
            windShader = wind;
            groundTexture = ground;
            rockTexture = rock;
        }

        private void Awake()
        {
            if (!animatorController || !celShader || !windShader)
            {
                Debug.LogError("VAT: assets da demo não vinculados. Use VAT → Abrir Demo Jogável do Mikhail.", this);
                return;
            }

            BuildStage();
            var hero = MikhailHumanoidRig.Anchor("Mikhail", transform, new Vector3(0, .02f, -1.5f));
            body = hero.gameObject.AddComponent<CharacterController>();
            body.height = 1.74f;
            body.center = Vector3.up * .87f;
            body.radius = .29f;
            body.minMoveDistance = 0;

            rig = hero.gameObject.AddComponent<MikhailHumanoidRig>();
            rig.Build(mikhailModel, katanaModel, animatorController,
                Palette("Casaco", new Color(.14f, .24f, .21f)), Palette("Aço", new Color(.56f, .63f, .64f)),
                Palette("Cabo", new Color(.10f, .19f, .15f)));
            ConvertModelMaterials(rig.transform);
            if (!rig.Animator.avatar || !rig.Animator.avatar.isValid || !rig.Animator.avatar.isHuman ||
                animatorController.animationClips.Length != MikhailDemoCatalog.Clips.Count)
            {
                Debug.LogError("VAT: rig ou clipes Humanoid inválidos. Abra novamente pelo menu VAT.", this);
                return;
            }
            rig.Animator.gameObject.AddComponent<MikhailAnimationEventRelay>().Arena = this;

            vfx = gameObject.AddComponent<MikhailVfxDirector>();
            vfx.Bind(windShader, rig);
            dummy = MikhailHumanoidRig.Anchor("Dummy Test", transform, new Vector3(0, .01f, .45f))
                .gameObject.AddComponent<TrainingDummyController>();
            dummy.Build(session.Dummy, Palette("Ferro envelhecido", new Color(.32f, .28f, .23f)),
                Palette("Marca", new Color(.74f, .27f, .20f)));
            cameraFocus = hero.position + Vector3.up;
            ready = true;
            Animate("Idle");
            PlaceCamera(1);
        }

        private Material Palette(string name, Color color, Texture2D texture = null, float tiling = 1)
        {
            var material = new Material(celShader) { name = name };
            material.SetColor("_BaseColor", color);
            material.SetFloat("_AmbientStrength", .42f);
            if (texture)
            {
                material.SetTexture("_BaseMap", texture);
                material.SetTextureScale("_BaseMap", Vector2.one * tiling);
            }
            materials.Add(material);
            return material;
        }

        private void ConvertModelMaterials(Transform root)
        {
            var remapped = new Dictionary<Material, Material>();
            foreach (var renderer in root.GetComponentsInChildren<Renderer>())
            {
                var slots = renderer.sharedMaterials;
                for (int i = 0; i < slots.Length; i++)
                {
                    var source = slots[i];
                    if (!source || source.shader == celShader) continue;
                    if (!remapped.TryGetValue(source, out var replacement))
                    {
                        var color = source.HasProperty("_BaseColor") ? source.GetColor("_BaseColor")
                            : source.HasProperty("_Color") ? source.GetColor("_Color") : Color.white;
                        var texture = source.HasProperty("_BaseMap") ? source.GetTexture("_BaseMap") as Texture2D
                            : source.HasProperty("_MainTex") ? source.GetTexture("_MainTex") as Texture2D : null;
                        replacement = Palette(source.name, color, texture);
                        remapped.Add(source, replacement);
                    }
                    slots[i] = replacement;
                }
                renderer.sharedMaterials = slots;
            }
        }

        private void BuildStage()
        {
            var stage = MikhailHumanoidRig.Anchor("Pátio do Vento", transform, Vector3.zero);
            var stone = Palette("Pedra escura", new Color(.38f, .41f, .43f), rockTexture, 2);
            var floor = Palette("Lajedo do pátio", new Color(.55f, .60f, .63f), groundTexture, 4);
            var ring = Palette("Arco de latão gasto", new Color(.42f, .40f, .32f), rockTexture);
            MikhailHumanoidRig.Piece("Lajedo", PrimitiveType.Cube, stage, new Vector3(0, -.15f, 0),
                new Vector3(16, .3f, 16), floor, true);
            MikhailHumanoidRig.Piece("Terreno", PrimitiveType.Cube, stage, new Vector3(0, -.45f, 0),
                new Vector3(140, .28f, 140), stone);
            for (int i = 0; i < 32; i++)
            {
                float angle = i * 11.25f;
                var p = Quaternion.Euler(0, angle, 0) * new Vector3(0, .004f, 5.4f);
                var tile = MikhailHumanoidRig.Piece("Marca no chão", PrimitiveType.Cube, stage, p,
                    new Vector3(.97f, .012f, .047f), ring);
                tile.transform.localRotation = Quaternion.Euler(0, angle, 0);
            }
            for (int i = -4; i <= 4; i++)
            {
                float x = i * 1.75f;
                MikhailHumanoidRig.Piece("Parapeito", PrimitiveType.Cube, stage, new Vector3(x, .43f, 7.2f),
                    new Vector3(1.7f, .86f, .85f), stone, true);
                if (i == 0 || Mathf.Abs(i) == 2 || Mathf.Abs(i) == 4)
                {
                    MikhailHumanoidRig.Piece("Pilar", PrimitiveType.Cube, stage,
                        new Vector3(x + (i == 0 ? 1.1f : 0), 1.22f, 7.48f), new Vector3(.76f, 2.45f, .91f), stone);
                    MikhailHumanoidRig.Piece("Pedra caída", PrimitiveType.Cube, stage, new Vector3(x, .19f, 6.55f),
                        new Vector3(.66f, .39f, .65f), stone).transform.localRotation = Quaternion.Euler(9, i * 17, 4);
                }
            }

            sun = MikhailHumanoidRig.Anchor("Sol • tarde nublada", stage, Vector3.zero).gameObject.AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.color = new Color(1, .91f, .77f);
            sun.intensity = 1.4f;
            sun.shadows = LightShadows.Soft;
            sun.transform.rotation = Quaternion.Euler(37, -38, 0);
            fill = MikhailHumanoidRig.Anchor("Rebote do céu", stage, Vector3.zero).gameObject.AddComponent<Light>();
            fill.type = LightType.Directional;
            fill.color = new Color(.48f, .67f, .82f);
            fill.intensity = .38f;
            fill.transform.rotation = Quaternion.Euler(23, 150, 0);
            RenderSettings.sun = sun;
            RenderSettings.ambientMode = AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(.36f, .42f, .46f);
            RenderSettings.fog = true;
            RenderSettings.fogColor = new Color(.22f, .29f, .33f);
            RenderSettings.fogMode = FogMode.ExponentialSquared;
            RenderSettings.fogDensity = .040f;

            view = MikhailHumanoidRig.Anchor("Câmera da demo", transform, Vector3.zero).gameObject.AddComponent<Camera>();
            view.tag = "MainCamera";
            view.clearFlags = CameraClearFlags.SolidColor;
            view.backgroundColor = RenderSettings.fogColor;
            view.fieldOfView = 53;
            view.nearClipPlane = .06f;
            view.farClipPlane = 75;
            view.gameObject.AddComponent<AudioListener>();
        }

        private void Update()
        {
            if (!ready) return;
            float dt = Time.deltaTime;
            session.Tick(dt);
            dummy.Step(dt);
            if (Pressed(Key.R, KeyCode.R))
                dummy.ResetTarget();

            bool hitStop = session.Dummy.HitStopRemaining > 0;
            rig.Animator.speed = hitStop ? 0 : 1;
            if (Pressed(Key.J, KeyCode.J) || Clicked(0))
            { buffered = ComboInput.Light; bufferTime = .36f; }
            if (Pressed(Key.K, KeyCode.K) || Clicked(1))
            { buffered = ComboInput.Heavy; bufferTime = .36f; }
            if (hitStop) return;

            var info = rig.Animator.GetCurrentAnimatorStateInfo(0);
            if (session.Active != null && Time.frameCount > actionStartedOn &&
                info.shortNameHash == Animator.StringToHash(session.Active.Name) && info.normalizedTime >= .98f)
                session.FinishAction();

            float x = (Held(Key.D, KeyCode.D) ? 1 : 0) - (Held(Key.A, KeyCode.A) ? 1 : 0);
            float z = (Held(Key.W, KeyCode.W) ? 1 : 0) - (Held(Key.S, KeyCode.S) ? 1 : 0);
            var look = new Vector3(-.40f, 0, .92f).normalized;
            move = Vector3.ClampMagnitude(Vector3.Cross(Vector3.up, look) * x + look * z, 1);
            bool walk = Held(Key.LeftAlt, KeyCode.LeftAlt) || Held(Key.RightAlt, KeyCode.RightAlt);
            bool airborne = !body.isGrounded && (Mathf.Abs(vertical) > .25f || rig.transform.position.y > .1f);
            session.Fighter.SetMoving(move.sqrMagnitude > .01f);
            bool jump = Pressed(Key.Space, KeyCode.Space) && !airborne && session.Active == null;
            if (jump) { vertical = 6.4f; airborne = true; }

            if (session.Active == null)
            {
                if (Pressed(Key.LeftShift, KeyCode.LeftShift) || Pressed(Key.RightShift, KeyCode.RightShift))
                {
                    dash = move.sqrMagnitude > .02f ? move.normalized : rig.transform.forward;
                    Face(dash);
                    StartAction(session.Dash());
                }
                else
                {
                    for (int i = 0; i < SkillKeys.Length; i++)
                        if (Pressed(SkillKeys[i], LegacySkillKeys[i]))
                        {
                            var clip = session.UseSkill(MikhailDemoCatalog.Skills[i].Skill.Value);
                            if (clip != null)
                            {
                                FaceTarget(clip.Impact.Range + 1.5f);
                                dash = rig.transform.forward;
                                StartAction(clip);
                            }
                            break;
                        }
                }
                if (buffered.HasValue && session.Active == null)
                {
                    FaceTarget(3.25f);
                    StartAction(session.Attack(buffered.Value, airborne));
                    buffered = null;
                }
            }
            bufferTime -= dt;
            if (bufferTime <= 0) buffered = null;

            if (session.Active == null && move.sqrMagnitude > .02f) Face(move);
            if (session.Active == null)
                Animate(airborne ? "Jump" : move.sqrMagnitude < .02f ? "Idle" : walk ? "Walk" : "Run");

            var clipActive = session.Active;
            Vector3 planar;
            if (clipActive?.Impact.Vfx == MikhailVfxKind.WindDash) planar = dash * 10.3f;
            else if (clipActive?.Impact.Vfx == MikhailVfxKind.BladeRibbon && info.normalizedTime < .55f &&
                Vector3.Distance(rig.transform.position, dummy.transform.position) > .85f)
                planar = rig.transform.forward * 2.3f;
            else planar = clipActive == null ? move * (walk ? 2.1f : 4.8f) : Vector3.zero;

            if (body.isGrounded && !jump) vertical = -2;
            else vertical -= 17.8f * dt;
            Vector3 next = rig.transform.position + planar * dt;
            next.x = Mathf.Clamp(next.x, -6.5f, 6.5f);
            next.z = Mathf.Clamp(next.z, -6.5f, 6.5f);
            body.Move(next - rig.transform.position + Vector3.up * (vertical * dt));
        }

        private void StartAction(MikhailDemoClip clip)
        {
            if (clip == null) return;
            if (clip.Skill == MikhailDemoSkillId.PassoDoCaoDeCaca)
                huntingDashStart = rig.transform.position;
            currentAnimation = null;
            actionStartedOn = Time.frameCount;
            Animate(clip.Name);
        }

        private static bool Pressed(Key key, KeyCode legacy)
        {
            if (Keyboard.current?[key].wasPressedThisFrame == true) return true;
#if ENABLE_LEGACY_INPUT_MANAGER
            return Input.GetKeyDown(legacy);
#else
            return false;
#endif
        }

        private static bool Held(Key key, KeyCode legacy)
        {
            if (Keyboard.current?[key].isPressed == true) return true;
#if ENABLE_LEGACY_INPUT_MANAGER
            return Input.GetKey(legacy);
#else
            return false;
#endif
        }

        private static bool Clicked(int button)
        {
            var mouse = Mouse.current;
            if (mouse != null && (button == 0 ? mouse.leftButton : mouse.rightButton).wasPressedThisFrame) return true;
#if ENABLE_LEGACY_INPUT_MANAGER
            return Input.GetMouseButtonDown(button);
#else
            return false;
#endif
        }

        private void Animate(string state)
        {
            if (state == currentAnimation) return;
            currentAnimation = state;
            rig.Animator.Play("Base Layer." + state, 0, 0);
        }

        private void Face(Vector3 direction)
        {
            if (direction.sqrMagnitude > .0001f) rig.transform.rotation = Quaternion.LookRotation(direction);
        }

        private void FaceTarget(float maxRange)
        {
            Vector3 toward = Vector3.ProjectOnPlane(dummy.transform.position - rig.transform.position, Vector3.up);
            if (toward.sqrMagnitude <= maxRange * maxRange && session.Dummy.Health > 0) Face(toward);
            else if (move.sqrMagnitude > .01f) Face(move);
        }

        private static System.Numerics.Vector2 GroundPoint(Vector3 point) => new System.Numerics.Vector2(point.x, point.z);

        public void OnDemoAnimationEvent(string eventName)
        {
            var impact = session.Active?.Impact;
            if (impact == null) return;
            bool huntingDash = session.Active.Skill == MikhailDemoSkillId.PassoDoCaoDeCaca;
            Vector3 toward = dummy.Center - rig.transform.position;
            Vector3 flat = Vector3.ProjectOnPlane(toward, Vector3.up);
            float aim = Vector3.Dot(flat.normalized, rig.transform.forward);
            bool inside = flat.magnitude <= impact.Range && Mathf.Abs(toward.y) < 2.5f &&
                (aim >= .53f || flat.sqrMagnitude < .12f);
            if (impact.Vfx == MikhailVfxKind.KineticTornado)
            {
                var facing = GroundPoint(rig.transform.forward);
                var chest = dummy.ChestCenter - rig.transform.position;
                var head = dummy.HeadCenter - rig.transform.position;
                inside = MikhailDemoHitGeometry.IsInsideTornado(GroundPoint(chest), facing, chest.y, TrainingDummyController.ChestRadius)
                    || MikhailDemoHitGeometry.IsInsideTornado(GroundPoint(head), facing, head.y, TrainingDummyController.HeadRadius);
            }
            else if (!inside && huntingDash && Mathf.Abs(toward.y) < 2.5f)
                inside = MikhailDemoHitGeometry.IsWithinDashSweep(GroundPoint(huntingDashStart),
                    GroundPoint(rig.transform.position), GroundPoint(dummy.Center));
            var fired = session.TriggerAnimationEvent(eventName, inside, out bool hit);
            if (fired == null) return;
            Vector3 origin = fired.Vfx == MikhailVfxKind.AuraBeam || fired.Vfx == MikhailVfxKind.WakazeSphere
                ? rig.CastHand.position : fired.Vfx == MikhailVfxKind.WindBlade ? rig.BladeRoot
                : fired.Vfx == MikhailVfxKind.KineticTornado ? rig.transform.position
                : rig.transform.position + Vector3.up * .70f;
            vfx.Dispatch(fired, origin, rig.transform.forward);
            if (hit)
            {
                dummy.Impact(huntingDash ? huntingDashStart : rig.transform.position);
                rig.Animator.speed = 0;
            }
        }

        private void LateUpdate()
        {
            if (ready) PlaceCamera(1 - Mathf.Exp(-9 * Time.deltaTime));
        }

        private void PlaceCamera(float follow)
        {
            cameraFocus = Vector3.Lerp(cameraFocus, rig.transform.position + Vector3.up * 1.02f, follow);
            bool cut = session.DarkenArena;
            var normal = new Vector3(2.55f, 2.45f, -5.7f);
            var forward = rig.transform.forward;
            var side = rig.transform.right;
            Vector3 position = cut ? rig.transform.position + side * 2.3f - forward * 2.1f + Vector3.up * 1.6f
                : cameraFocus + normal;
            Vector3 target = cut ? rig.transform.position + forward * 2.6f + Vector3.up * 1.12f : cameraFocus + Vector3.forward * .9f;
            view.transform.SetPositionAndRotation(position, Quaternion.LookRotation(target - position));
            view.fieldOfView = cut ? 59 : 53;
            sun.intensity = cut ? .34f : 1.4f;
            fill.intensity = cut ? .12f : .38f;
            RenderSettings.ambientLight = cut ? new Color(.10f, .14f, .16f) : new Color(.36f, .42f, .46f);
            view.backgroundColor = cut ? new Color(.066f, .10f, .13f) : RenderSettings.fogColor;
        }

        private void OnGUI()
        {
            if (!ready || Event.current.type != EventType.Repaint) return;
            if (tiny == null)
            {
                tiny = Style(13, TextAnchor.MiddleLeft, new Color(.82f, .88f, .88f));
                heading = Style(21, TextAnchor.MiddleLeft, Silver);
                countLabel = Style(24, TextAnchor.MiddleRight, Silver);
                floating = Style(23, TextAnchor.MiddleCenter, new Color(1, .81f, .51f));
                right = Style(13, TextAnchor.MiddleRight, Silver);
            }
            float factor = Mathf.Min(Screen.width / 960f, Screen.height / 600f);
            float width = Screen.width / factor, height = Screen.height / factor;
            var old = GUI.matrix;
            GUI.matrix = Matrix4x4.Scale(new Vector3(factor, factor, 1));
            Box(22, 20, 240, 94, Ink);
            GUI.Label(new Rect(36, 24, 213, 27), "MIKHAIL  /  PÁTIO DO VENTO", heading);
            Meter(36, 56, 210, session.Fighter.Health / session.Fighter.MaxHealth, new Color(.49f, .76f, .56f));
            Meter(36, 64, 210, session.Combos.Energy / session.Combos.MaxEnergy, new Color(.30f, .69f, .82f));
            GUI.Label(new Rect(36, 76, 212, 25), session.SilverRemaining > 0
                ? $"FORMA PRATEADA  ·  {session.SilverRemaining:0.0}s" : "VIDA  /  ENERGIA", tiny);

            float dx = width - 266;
            Box(dx, 20, 244, 112, Ink);
            GUI.Label(new Rect(dx + 14, 24, 220, 27), "DUMMY TEST", heading);
            GUI.Label(new Rect(dx + 14, 51, 216, 20), $"HP  {dummy.Model.Health:0} / {TrainingDummyModel.MaxHealth}", tiny);
            Meter(dx + 14, 73, 215, dummy.Model.Health / TrainingDummyModel.MaxHealth, new Color(.69f, .33f, .28f));
            GUI.Label(new Rect(dx + 14, 81, 216, 18), dummy.Model.IsStaggered
                ? "POSTURA QUEBRADA" : $"POSTURA  {dummy.Model.Posture:0} / {TrainingDummyModel.MaxPosture}", tiny);
            Meter(dx + 14, 103, 215, dummy.Model.Posture / TrainingDummyModel.MaxPosture, new Color(.82f, .63f, .32f));

            GUI.Label(new Rect(width - 300, 138, 268, 34), $"{dummy.Model.Combo} × COMBO", countLabel);
            GUI.Label(new Rect(width - 246, 172, 214, 19), $"{dummy.Model.Dps:0.0} DPS  /  5 S", right);
            var marker = view.WorldToScreenPoint(dummy.Center + Vector3.up * .96f);
            if (marker.z > 0)
            {
                int n = 0;
                foreach (var damage in dummy.Model.Damage)
                {
                    if (damage.Age >= TrainingDummyModel.DamageLabelSeconds) continue;
                    float px = marker.x / factor + ((n++ % 3) - 1) * 24;
                    float py = (Screen.height - marker.y) / factor - damage.Age * 72;
                    var previous = GUI.color;
                    GUI.color = new Color(1, 1, 1, 1 - damage.Age);
                    GUI.Label(new Rect(px - 46, py, 92, 30), $"-{damage.Amount:0}", floating);
                    GUI.color = previous;
                }
            }
            float start = (width - 888) * .5f;
            for (int i = 0; i < MikhailDemoCatalog.Skills.Count; i++)
            {
                var skill = MikhailDemoCatalog.Skills[i];
                float cooldown = session.Cooldown(skill.Skill.Value);
                float left = start + i * 148;
                Box(left, height - 97, 143, 48, Ink);
                GUI.Label(new Rect(left + 8, height - 96, 130, 19),
                    cooldown > 0 ? $"{i + 1}   ·   {cooldown:0.0}s" : $"{i + 1}   ·   {skill.Cost:0} EN", tiny);
                GUI.Label(new Rect(left + 8, height - 77, 134, 21), skill.Title, tiny);
                Meter(left, height - 51, 143, 1 - cooldown / skill.Cooldown, Silver);
            }
            GUI.Label(new Rect(start, height - 38, 890, 21),
                "WASD Mover    ·    Alt Andar    ·    Shift Esquiva    ·    Espaço Pular    ·    J / LMB Leve    ·    K / RMB Pesado    ·    R Reiniciar alvo", tiny);
            GUI.matrix = old;
        }

        private static GUIStyle Style(int size, TextAnchor align, Color text) =>
            new GUIStyle(GUI.skin.label) { fontSize = size, alignment = align, normal = { textColor = text } };

        private static void Box(float x, float y, float w, float h, Color color)
        {
            Color previous = GUI.color;
            GUI.color = color;
            GUI.DrawTexture(new Rect(x, y, w, h), Texture2D.whiteTexture);
            GUI.color = previous;
        }

        private static void Meter(float x, float y, float w, float fraction, Color color)
        {
            Box(x, y, w, 4, new Color(.18f, .24f, .25f));
            if (fraction > 0) Box(x, y, w * Mathf.Clamp01(fraction), 4, color);
        }

        private void OnDestroy()
        {
            foreach (var material in materials) Destroy(material);
        }
    }
}
