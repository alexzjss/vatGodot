using System;
using UnityEngine;
using UnityEngine.InputSystem;
using UnityEngine.InputSystem.Controls;
using VAT.Core.Combat;
using VAT.Runtime.VerticalSlice;

namespace VAT.Runtime.Combat
{
    [DisallowMultipleComponent]
    [DefaultExecutionOrder(-10)]
    public sealed class TrainingSandboxUI : MonoBehaviour
    {
        [Serializable]
        public sealed class ImportedCharacter
        {
            public string Id;
            public GameObject Model;
        }

        private enum CameraMode { Locked, Orbit, Free, FrontThreeQuarter }

        private static readonly (string Label, string Clip)[] Animations =
        {
            ("Idle", "Idle"), ("Walk", "Walk"), ("Run", "Run"), ("Sprint", "Sprint"),
            ("Jump · saída", "Jump_Start"), ("Jump · ar", "Jump_Air"), ("Land", "Land"),
            ("Dash", "Dash_Forward"), ("Dash →", "Dash_Side"), ("Dash ←", "Dash_Side_Left"),
            ("Dash ré", "Dash_Back"), ("Light 1", "Attack_Light_1"), ("Light 2", "Attack_Light_2"),
            ("Light 3", "Attack_Light_3"), ("Light 4", "Attack_Light_4"), ("Heavy", "Attack_Heavy"),
            ("Air", "Attack_Air"), ("Guard", "Guard_Loop"), ("Parry", "Parry"), ("Hit", "Hit_React"),
            ("Stagger", "Stagger"), ("Knockdown", "Knockdown"), ("Get up", "Knockdown_Getup")
        };

        [SerializeField] private FighterController[] heroes = Array.Empty<FighterController>();
        [SerializeField] private ImportedCharacter[] imported = Array.Empty<ImportedCharacter>();
        [SerializeField] private FighterController dummy;
        [SerializeField] private ArenaCameraRig cameraRig;
        [SerializeField] private PrologueVerticalSliceController prologue;
        [SerializeField] private Transform dummySpawn;
        [SerializeField] private FighterController importedFighter;
        [SerializeField] private Transform importedVisual;

        private GameObject modelPreview;
        private int heroIndex;
        private bool open;
        private bool showCatalog;
        private bool dummyGuards;
        private readonly TrainingDamageReadout damage = new();
        private Vector2 panelScroll;
        private string filter = "";
        private string status;
        private Rect panel;
        private bool editingFilter;
        private CameraMode cameraMode;
        private float yaw, pitch = 18, orbitDistance = 4;
        private GUIStyle wrapped;

        internal bool IsOpen => open && (prologue == null || prologue.TrainingFighter != null);
        private FighterController Active => prologue != null ? prologue.TrainingFighter :
            modelPreview != null ? importedFighter : heroIndex < heroes.Length ? heroes[heroIndex] : null;
        private MikhailMotion Motion => Active == null ? null : Active.GetComponent<MikhailMotion>();

        public void Configure(FighterController[] cast, ImportedCharacter[] catalog, FighterController target,
            ArenaCameraRig view, Transform resetPoint, PrologueVerticalSliceController campaign = null,
            FighterController catalogFighter = null, Transform catalogVisual = null)
        {
            heroes = cast;
            imported = catalog;
            dummy = target;
            cameraRig = view;
            dummySpawn = resetPoint;
            prologue = campaign;
            importedFighter = catalogFighter;
            importedVisual = catalogVisual;
        }

        private void Start()
        {
            if (prologue != null) return;
            cameraMode = CameraMode.Orbit;
            AimCamera();
        }

        private void Update()
        {
            if (prologue != null && Active == null)
            {
                if (open) SetOpen(false);
                return;
            }
            var keyboard = Keyboard.current;
            if (keyboard?.f1Key.wasPressedThisFrame == true ||
                (prologue == null && keyboard?.tabKey.wasPressedThisFrame == true))
                SetOpen(!open);

            if (prologue == null)
            {
                if (Active != null)
                {
                    bool controls = cameraMode != CameraMode.Free && !editingFilter;
                    Active.ConfigureTrainingInput(dummy, cameraRig.transform, controls, !PointerOverPanel(Mouse.current));
                    if (!controls) Active.SetMove(Vector2.zero);
                    if (controls && keyboard != null && Active.HasMikhailSkills)
                        for (int i = 0; i < MikhailMotion.SkillNames.Length; i++)
                            if (keyboard[(Key)((int)Key.Digit1 + i)].wasPressedThisFrame) TrySkill(i);
                }
                if (dummyGuards && dummy.Combat.IsFree) dummy.Combat.TryStartGuard();
            }
        }

        private void LateUpdate()
        {
            if (dummy.Combat != null && (prologue == null || Active != null))
                damage.Observe(dummy.Combat.Health);
            if (cameraMode == CameraMode.Locked) return;
            var focus = Focus;
            if (focus == null) return;

            var view = cameraRig.transform;
            if (cameraMode == CameraMode.FrontThreeQuarter)
            {
                var point = focus.position + Vector3.up;
                var offset = Quaternion.AngleAxis(35, Vector3.up) * focus.forward * 3.1f + Vector3.up * .22f;
                view.SetPositionAndRotation(point + offset, Quaternion.LookRotation(-offset));
                return;
            }
            var mouse = Mouse.current;
            bool overPanel = PointerOverPanel(mouse);
            if (mouse != null && !overPanel)
            {
                if (mouse.middleButton.isPressed)
                {
                    var delta = mouse.delta.ReadValue();
                    yaw += delta.x * .18f;
                    pitch = Mathf.Clamp(pitch - delta.y * .18f, -65, 80);
                }
                if (cameraMode == CameraMode.Orbit)
                    orbitDistance = Mathf.Clamp(orbitDistance - mouse.scroll.ReadValue().y * .005f, 1.2f, 18);
            }
            var rotation = Quaternion.Euler(pitch, yaw, 0);
            if (cameraMode == CameraMode.Orbit)
            {
                var point = focus.position + Vector3.up * 1.1f;
                view.SetPositionAndRotation(point - rotation * Vector3.forward * orbitDistance, rotation);
            }
            else
            {
                var key = Keyboard.current;
                Vector3 input = Vector3.zero;
                if (key != null && !overPanel)
                    input = new Vector3(Axis(key.dKey, key.aKey), Axis(key.eKey, key.qKey), Axis(key.wKey, key.sKey));
                view.SetPositionAndRotation(view.position + rotation * Vector3.ClampMagnitude(input, 1)
                    * (Time.unscaledDeltaTime * 5), rotation);
            }
        }

        private bool PointerOverPanel(Mouse mouse)
        {
            if (!IsOpen || mouse == null) return false;
            var pointer = mouse.position.ReadValue();
            return panel.Contains(new Vector2(pointer.x, Screen.height - pointer.y));
        }

        private static float Axis(KeyControl positive, KeyControl negative) =>
            (positive.isPressed ? 1 : 0) - (negative.isPressed ? 1 : 0);

        private Transform Focus => Active?.transform;

        private void SetOpen(bool value)
        {
            open = value;
            if (open)
            {
                if (prologue != null)
                {
                    Active?.SetMove(Vector2.zero);
                    Active?.Combat.ReleaseGuard();
                    dummy.SetMove(Vector2.zero);
                }
            }
            else
            {
                editingFilter = false;
                Motion?.StopPreview();
                if (prologue != null) SetCamera(CameraMode.Locked);
                else if (cameraMode == CameraMode.Free) SetCamera(CameraMode.Orbit);
            }
        }

        private void SetCamera(CameraMode mode)
        {
            yaw = cameraRig.transform.eulerAngles.y;
            pitch = Mathf.DeltaAngle(0, cameraRig.transform.eulerAngles.x);
            cameraMode = mode;
            AimCamera();
        }

        private void AimCamera()
        {
            cameraRig.enabled = cameraMode == CameraMode.Locked;
            if (!cameraRig.enabled) return;
            if (Active != null)
                cameraRig.SetTargets(Active, prologue != null ? dummy.transform : null, 1.1f);
        }

        private void SelectHero(int index)
        {
            if (prologue != null)
            {
                if (!prologue.TryTrainingSwap(heroes[index])) status = "Este herói não pode entrar agora.";
                else
                {
                    status = null;
                    AimCamera();
                }
                return;
            }
            if (Active == heroes[index]) return;
            var old = Active;
            var position = old.transform.position;
            var rotation = old.transform.rotation;
            if (modelPreview != null)
            {
                modelPreview.SetActive(false);
                Destroy(modelPreview);
                modelPreview = null;
                importedFighter.gameObject.SetActive(false);
            }
            old.gameObject.SetActive(false);
            heroIndex = index;
            var fighter = heroes[index];
            fighter.transform.rotation = rotation;
            fighter.PlaceAt(position);
            fighter.gameObject.SetActive(true);
            status = null;
            AimCamera();
        }

        private void InspectModel(ImportedCharacter entry)
        {
            if (entry.Model == null)
            {
                status = "O FBX selecionado não está disponível.";
                return;
            }
            var source = Active;
            if (modelPreview != null)
            {
                modelPreview.SetActive(false);
                Destroy(modelPreview);
            }
            var position = source.transform.position;
            var rotation = source.transform.rotation;
            if (source != importedFighter) source.gameObject.SetActive(false);
            importedFighter.PlaceAt(position);
            importedFighter.transform.rotation = rotation;
            importedFighter.gameObject.SetActive(true);
            modelPreview = Instantiate(entry.Model, importedVisual, false);
            modelPreview.name = entry.Id;
            var joints = modelPreview.GetComponentsInChildren<Transform>(true);
            var left = Array.Find(joints, joint => joint.name == "haL");
            var right = Array.Find(joints, joint => joint.name == "haR");
            if (left != null && right != null)
            {
                var forward = Vector3.Cross(Vector3.ProjectOnPlane(right.position - left.position, Vector3.up), Vector3.up);
                if (forward.sqrMagnitude > .001f)
                    modelPreview.transform.rotation = Quaternion.FromToRotation(forward, importedFighter.transform.forward) *
                        modelPreview.transform.rotation;
            }
            var renderers = modelPreview.GetComponentsInChildren<Renderer>();
            if (renderers.Length > 0)
            {
                var bounds = renderers[0].bounds;
                foreach (var renderer in renderers) bounds.Encapsulate(renderer.bounds);
                modelPreview.transform.position += Vector3.up * (position.y - bounds.min.y);
            }
            status = "Modelo com controles básicos, sem clipes ou habilidades configurados. Escolha um herói do trio para testar animações.";
            SetCamera(CameraMode.Orbit);
        }

        private void TrySkill(int index)
        {
            Motion?.StopPreview();
            status = Active.TryTechnique(index) ? MikhailMotion.SkillNames[index].Replace('_', ' ') :
                "Habilidade indisponível. Aguarde a recuperação ou zere a recarga.";
        }

        private void OnGUI()
        {
            if (Active == null && modelPreview == null) return;
            if (!IsOpen)
            {
                GUI.Label(new Rect(16, Screen.height - 29, 320, 25), prologue == null
                    ? "F1 / Tab · abrir painel de testes" : "F1 · abrir painel de testes");
                return;
            }

            wrapped ??= new GUIStyle(GUI.skin.label) { wordWrap = true };
            float width = Mathf.Min(Screen.width - 24, Mathf.Clamp(Screen.width * .38f, 280, 475));
            panel = new Rect(Screen.width - width - 12, 12, width, Screen.height - 24);
            GUILayout.BeginArea(panel, GUI.skin.box);
            GUILayout.BeginHorizontal();
            GUILayout.Label("VAT  /  ARENA DE TESTES");
            if (GUILayout.Button("Fechar · F1", GUILayout.Width(93))) SetOpen(false);
            GUILayout.EndHorizontal();
            panelScroll = GUILayout.BeginScrollView(panelScroll);
            DrawRoster();
            DrawActions();
            DrawCamera();
            if (!string.IsNullOrEmpty(status)) GUILayout.Label(status, wrapped);
            GUILayout.EndScrollView();
            GUILayout.EndArea();
        }

        private void DrawRoster()
        {
            GUILayout.Label($"PERSONAGEM  /  {(modelPreview != null ? modelPreview.name : Focus?.name)}");
            GUILayout.BeginHorizontal();
            for (int i = 0; i < heroes.Length; i++)
                if (GUILayout.Button(heroes[i].name)) SelectHero(i);
            GUILayout.EndHorizontal();
            if (prologue != null) return;
            showCatalog = GUILayout.Toggle(showCatalog, $"  Inspecionar outros modelos ({imported.Length})");
            editingFilter = false;
            if (!showCatalog) return;
            GUILayout.Label("Filtrar por nome");
            GUI.SetNextControlName("TrainingModelFilter");
            filter = GUILayout.TextField(filter);
            editingFilter = GUI.GetNameOfFocusedControl() == "TrainingModelFilter";
            string query = filter.Trim();
            int matches = 0;
            foreach (var item in imported)
            {
                if (item.Id.IndexOf(query, StringComparison.OrdinalIgnoreCase) < 0) continue;
                matches++;
                if (GUILayout.Button(item.Id)) InspectModel(item);
            }
            if (matches == 0) GUILayout.Label("Nenhum modelo encontrado.");
        }

        private void DrawActions()
        {
            GUILayout.Space(7);
            GUILayout.Label("ANIMAÇÕES  /  PRÉVIA SEM DANO");
            var motion = Motion;
            int columns = panel.width < 335 ? 2 : 3;
            for (int i = 0; i < Animations.Length; i += columns)
            {
                GUILayout.BeginHorizontal();
                for (int j = i; j < Mathf.Min(i + columns, Animations.Length); j++)
                {
                    if (!Button(Animations[j].Label, motion != null)) continue;
                    status = motion.Preview(Animations[j].Clip) ? "Prévia: " + Animations[j].Label :
                        "Clipe indisponível ou ação em andamento.";
                }
                GUILayout.EndHorizontal();
            }
            if (Button("Encerrar prévia", motion != null)) motion.StopPreview();
            GUILayout.Space(7);
            GUILayout.Label("HABILIDADES  /  COMBATE REAL");
            if (Active != null && Active.HasMikhailSkills)
            {
                for (int i = 0; i < MikhailMotion.SkillNames.Length; i++)
                {
                    float cooldown = Active.SkillCooldownLeft(i);
                    if (Button($"{i + 1} · {MikhailMotion.SkillNames[i].Replace('_', ' ')}"
                        + (cooldown > 0 ? $"   ({cooldown:0.0}s)" : ""), cooldown <= 0)) TrySkill(i);
                }
                if (prologue == null && GUILayout.Button("Zerar recargas")) Active.ClearSkillCooldowns();
            }
            else if (Active != null && Active.SkillCount > 0)
                GUILayout.Label($"Use 1–{Active.SkillCount} para as técnicas deste herói com o painel fechado.", wrapped);
            else GUILayout.Label("Sem habilidades configuradas para este modelo.", wrapped);

            var combat = dummy.Combat;
            if (combat == null) return;
            GUILayout.Label($"{(prologue != null ? dummy.name : "Dummy")}  •  PV {combat.Health:0}/{combat.MaxHealth:0}" +
                $"  •  Postura {combat.Guard:0}/{combat.MaxGuard:0}\nÚltimo dano: {damage.LastDamage:0.#}", wrapped);
            if (prologue != null) return;
            bool guard = GUILayout.Toggle(dummyGuards, "  Dummy defende");
            if (guard != dummyGuards && !guard) combat.ReleaseGuard();
            dummyGuards = guard;
            if (GUILayout.Button("Restaurar dummy"))
            {
                dummy.ResetTrainingDummy(dummySpawn.position);
                damage.Reset();
            }
        }

        private void DrawCamera()
        {
            GUILayout.Space(7);
            GUILayout.Label("CÂMERA");
            GUILayout.BeginHorizontal();
            CameraButton(CameraMode.Locked, "Travar");
            CameraButton(CameraMode.Orbit, "Orbitar");
            CameraButton(CameraMode.Free, "Livre");
            GUILayout.EndHorizontal();
            CameraButton(CameraMode.FrontThreeQuarter, "Frente / 3/4");
            if (cameraMode is CameraMode.Orbit or CameraMode.Free)
                GUILayout.Label(cameraMode == CameraMode.Orbit ? "Botão do meio: orbitar • Roda: zoom" :
                    "Botão do meio: olhar • WASD: mover • Q/E: descer/subir", wrapped);
        }

        private void CameraButton(CameraMode mode, string label)
        {
            if (Button(label, cameraMode != mode)) SetCamera(mode);
        }

        private static bool Button(string label, bool enabled)
        {
            bool previous = GUI.enabled;
            GUI.enabled = previous && enabled;
            bool pressed = GUILayout.Button(label);
            GUI.enabled = previous;
            return pressed;
        }
    }
}
