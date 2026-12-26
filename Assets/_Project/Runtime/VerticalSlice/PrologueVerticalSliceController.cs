using System;
using System.Linq;
using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.Combat;
using VAT.Core.Skills;
using VAT.Core.Story;
using VAT.Runtime.Combat;
using VAT.Runtime.Skills;
using VAT.Runtime.Story;

namespace VAT.Runtime.VerticalSlice
{
    [DisallowMultipleComponent]
    public sealed class PrologueVerticalSliceController : MonoBehaviour
    {
        [Serializable]
        public sealed class HeroActor
        {
            public string Id;
            public FighterController Fighter;
            public Transform Visual;
        }

        [SerializeField] private TextAsset campaignSeed;
        [SerializeField] private TextAsset trioSeed;
        [SerializeField] private TextAsset battlesSeed;
        [SerializeField] private DialogueStageDirector dialogue;
        [SerializeField] private ArenaCameraRig cameraRig;
        [SerializeField] private Transform introView;
        [SerializeField] private GameObject stage;
        [SerializeField] private GameObject arena;
        [SerializeField] private HeroActor[] actors = Array.Empty<HeroActor>();
        [SerializeField] private FighterController enemy;
        [SerializeField] private Transform enemyVisual;
        [SerializeField] private Transform heroStart;
        [SerializeField] private Transform enemyStart;

        private PrologueSliceFlow flow;
        private HeroActor[] trio;
        private string error;
        private float enemyCooldown;
        private int enemyStrike;
        private bool guardHeld;
        private GUIStyle wrapped;
        private SkillAnimationSpec[][] skillChoices;
        private int[] skillIndices;

        private HeroActor Active => trio[flow.Party.ActiveIndex];
        private SkillAnimationSpec SelectedSkill
        {
            get
            {
                var index = flow.Party.ActiveIndex;
                return skillChoices[index].ElementAtOrDefault(skillIndices[index]);
            }
        }

        public void Configure(TextAsset campaign, TextAsset kits, TextAsset battles,
            DialogueStageDirector stageDirector, ArenaCameraRig camera, Transform stageView, GameObject stageRoot,
            GameObject arenaRoot, HeroActor[] cast, FighterController boss, Transform bossVisual,
            Transform playerSpawn, Transform bossSpawn)
        {
            campaignSeed = campaign;
            trioSeed = kits;
            battlesSeed = battles;
            dialogue = stageDirector;
            cameraRig = camera;
            introView = stageView;
            stage = stageRoot;
            arena = arenaRoot;
            actors = cast;
            enemy = boss;
            enemyVisual = bossVisual;
            heroStart = playerSpawn;
            enemyStart = bossSpawn;
        }

        private void Start()
        {
            try
            {
                if (campaignSeed == null || trioSeed == null || battlesSeed == null || dialogue == null ||
                    cameraRig == null || introView == null || stage == null || arena == null || enemy == null ||
                    enemyVisual == null || heroStart == null || enemyStart == null)
                    throw new InvalidOperationException("Referências da cena ou seeds ausentes.");

                flow = new PrologueSliceFlow(LoreSeedLoader.LoadCampaignJson(campaignSeed.text),
                    LoreSeedLoader.LoadTrioKitJson(trioSeed.text), LoreSeedLoader.LoadBattlesJson(battlesSeed.text));
                trio = flow.Trio.Select(kit => actors.Single(actor => actor.Id == kit.Id)).ToArray();
                if (trio.Any(actor => actor.Fighter == null || actor.Visual == null))
                    throw new InvalidOperationException("Falta um lutador ou modelo do trio.");
                skillChoices = trio.Select(actor =>
                {
                    var director = actor.Fighter.GetComponent<SkillAnimationDirector>();
                    return director == null ? Array.Empty<SkillAnimationSpec>() : SkillCatalog.GetForCharacter(director.Character).ToArray();
                }).ToArray();
                skillIndices = new int[trio.Length];
                arena.SetActive(false);
                stage.SetActive(true);
                cameraRig.SetTargets(null, null);
                cameraRig.transform.SetPositionAndRotation(introView.position, introView.rotation);
                dialogue.Present(flow.CurrentDialogue);
            }
            catch (Exception exception)
            {
                flow = null;
                error = $"Não foi possível iniciar a vertical slice: {exception.Message}";
                Debug.LogError(error, this);
            }
        }

        private void Update()
        {
            if (flow == null) return;
            var keyboard = Keyboard.current;
            var pad = Gamepad.current;
            bool confirm = keyboard?.enterKey.wasPressedThisFrame == true || pad?.buttonSouth.wasPressedThisFrame == true;
            switch (flow.State)
            {
                case PrologueSliceState.IntroDialogue:
                    if (!confirm && keyboard?.spaceKey.wasPressedThisFrame != true) return;
                    flow.AdvanceDialogue();
                    if (flow.State == PrologueSliceState.IntroDialogue) dialogue.Present(flow.CurrentDialogue);
                    else StartArena();
                    return;
                case PrologueSliceState.Victory:
                    return;
                case PrologueSliceState.Defeat:
                    if (confirm && flow.Retry()) StartArena();
                    return;
            }

            flow.Tick(Time.deltaTime);
            if (flow.State != PrologueSliceState.BattleActive)
            {
                StopArena();
                return;
            }

            bool forfeit = keyboard?.enterKey.wasPressedThisFrame == true || pad?.selectButton.wasPressedThisFrame == true;
            if (forfeit && flow.ForfeitKnockedDownParty())
            {
                StopArena();
                return;
            }

            var moves = new Vector2(Axis(keyboard?.dKey.isPressed == true, keyboard?.aKey.isPressed == true),
                Axis(keyboard?.wKey.isPressed == true, keyboard?.sKey.isPressed == true));
            if (pad != null) moves = Vector2.ClampMagnitude(moves + pad.leftStick.ReadValue(), 1);
            if (keyboard?.tabKey.wasPressedThisFrame == true || pad?.rightShoulder.wasPressedThisFrame == true)
                SwapHero();
            if (keyboard?.fKey.wasPressedThisFrame == true || pad?.buttonSouth.wasPressedThisFrame == true)
                Rise();
            var fighter = Active.Fighter;
            fighter.SetMove(moves);
            bool holdGuard = keyboard?.qKey.isPressed == true || pad?.leftShoulder.isPressed == true;
            if (holdGuard && !guardHeld) fighter.Combat.TryStartGuard();
            if (!holdGuard && guardHeld) fighter.Combat.ReleaseGuard();
            guardHeld = holdGuard;

            if (keyboard?.jKey.wasPressedThisFrame == true || Mouse.current?.leftButton.wasPressedThisFrame == true ||
                pad?.buttonWest.wasPressedThisFrame == true) fighter.TryAttack(ComboInput.Light);
            if (keyboard?.kKey.wasPressedThisFrame == true || pad?.buttonNorth.wasPressedThisFrame == true)
                fighter.TryAttack(ComboInput.Heavy);
            if (keyboard?.cKey.wasPressedThisFrame == true || pad?.dpad.right.wasPressedThisFrame == true)
            {
                var index = flow.Party.ActiveIndex;
                if (skillChoices[index].Length > 0)
                    skillIndices[index] = (skillIndices[index] + 1) % skillChoices[index].Length;
            }
            if (keyboard?.eKey.wasPressedThisFrame == true || pad?.buttonEast.wasPressedThisFrame == true)
            {
                var selected = SelectedSkill;
                if (selected != null && selected.Category != SkillCategory.Ultimate) fighter.TryCatalogSkill(selected);
            }
            if (keyboard?.rKey.wasPressedThisFrame == true || pad?.rightTrigger.wasPressedThisFrame == true)
            {
                var selected = SelectedSkill;
                var ultimate = selected?.Category == SkillCategory.Ultimate
                    ? selected : skillChoices[flow.Party.ActiveIndex].FirstOrDefault(spec => spec.Category == SkillCategory.Ultimate);
                if (ultimate != null) fighter.TryCatalogSkill(ultimate);
                else fighter.TryUltimate();
            }
            var skillDirector = fighter.GetComponent<SkillAnimationDirector>();
            if (keyboard?.escapeKey.wasPressedThisFrame == true) skillDirector?.SkipCinematic();
            if (keyboard?.hKey.wasPressedThisFrame == true || pad?.dpad.up.wasPressedThisFrame == true)
                fighter.Combat.TryDrinkFlask();

            TickEnemy(fighter);
            if (skillDirector?.Current != null)
                Active.Visual.SetLocalPositionAndRotation(Vector3.zero, Quaternion.identity);
            else
                Pose(Active.Visual, fighter.Combat.State, false);
            Pose(enemyVisual, enemy.Combat.State, true);
        }

        private void StartArena()
        {
            dialogue.EndStage();
            stage.SetActive(false);
            for (int i = 0; i < trio.Length; i++)
            {
                var actor = trio[i];
                actor.Fighter.gameObject.SetActive(i == flow.Party.ActiveIndex);
                actor.Fighter.enabled = true;
                actor.Fighter.BindCombat(flow.Party.Heroes[i].Combat, flow.Party.Heroes[i].Combo);
                actor.Fighter.PlaceAt(heroStart.position);
                actor.Fighter.Configure(enemy, cameraRig.transform, false);
                Pose(actor.Visual, CombatState.Idle, false);
            }
            enemy.BindCombat(flow.Boss, new ComboSystem());
            enemy.enabled = true;
            enemy.PlaceAt(enemyStart.position);
            Pose(enemyVisual, CombatState.Idle, true);
            enemyCooldown = 0.8f;
            enemyStrike = 0;
            guardHeld = false;
            arena.SetActive(true);
            FocusOnActive();
        }

        private void StopArena()
        {
            Active.Fighter.enabled = false;
            enemy.enabled = false;
        }

        private void SwapHero()
        {
            var old = Active.Fighter;
            int index = flow.Party.ActiveIndex;
            for (int offset = 1; offset < trio.Length; offset++)
                if (flow.Party.TrySwap((index + offset) % trio.Length))
                {
                    ApplySwap(old);
                    return;
                }
        }

        private void ApplySwap(FighterController old)
        {
            old.Combat.ReleaseGuard();
            old.SetMove(Vector2.zero);
            Active.Fighter.PlaceAt(old.transform.position);
            Active.Fighter.transform.rotation = old.transform.rotation;
            old.gameObject.SetActive(false);
            Active.Fighter.gameObject.SetActive(true);
            guardHeld = false;
            FocusOnActive();
        }

        private void Rise()
        {
            var old = Active.Fighter;
            if (old.TryRise() || old.Combat.State != CombatState.Dead) return;
            for (int index = 0; index < trio.Length; index++)
            {
                var combat = flow.Party.Heroes[index].Combat;
                if (!combat.TryRise()) continue;
                combat.FinishAction();
                if (flow.Party.TrySwap(index)) ApplySwap(old);
                return;
            }
        }

        private void FocusOnActive()
        {
            enemy.Configure(Active.Fighter, null, false);
            cameraRig.SetTargets(Active.Fighter, enemy.transform, 1.1f);
        }

        private void TickEnemy(FighterController target)
        {
            if (enemy.Combat.Health <= 0 || !target.Combat.IsStanding)
            {
                enemy.SetMove(Vector2.zero);
                return;
            }

            enemyCooldown -= Time.deltaTime;
            var delta = target.transform.position - enemy.transform.position;
            var plane = new Vector2(delta.x, delta.z);
            enemy.SetMove(plane.sqrMagnitude > 2.05f * 2.05f ? plane.normalized : Vector2.zero);
            if (enemyCooldown > 0 || plane.sqrMagnitude > 2.25f * 2.25f || !enemy.Combat.IsFree) return;
            if (enemy.TryAttack(enemyStrike % 3 == 2 ? ComboInput.Heavy : ComboInput.Light))
            {
                enemyStrike++;
                enemyCooldown = 1.05f;
                if (target.Combat.State == CombatState.PerfectParry)
                {
                    enemy.ReceiveHit(12, 0);
                    enemyCooldown = 1.5f;
                }
            }
        }

        private static void Pose(Transform visual, CombatState state, bool boss)
        {
            float walking = Mathf.Sin(Time.time * 14);
            var tilt = state switch
            {
                CombatState.Move => Quaternion.Euler(8, 0, walking * 4),
                CombatState.GroundCombo or CombatState.AirCombo => Quaternion.Euler(15, walking * 22, -walking * 8),
                CombatState.Ultimate => Quaternion.Euler(-8, walking * 32, 0),
                CombatState.Hitstun => Quaternion.Euler(-17, 0, 8),
                CombatState.Knockdown or CombatState.Dead => Quaternion.Euler(0, 0, 82),
                CombatState.Guard or CombatState.PerfectParry => Quaternion.Euler(7, 20, 0),
                _ => Quaternion.identity
            };
            visual.localRotation = Quaternion.Slerp(visual.localRotation, tilt, 1 - Mathf.Exp(-14 * Time.deltaTime));
            visual.localPosition = new Vector3(0, state == CombatState.Move ? Mathf.Abs(walking) * (boss ? .09f : .045f) : 0, 0);
        }

        private void OnGUI()
        {
            if (flow == null && string.IsNullOrEmpty(error)) return;
            wrapped ??= new GUIStyle(GUI.skin.label) { wordWrap = true, fontSize = 17 };
            if (flow == null)
            {
                GUI.Box(new Rect(16, 16, Screen.width - 32, 70), error);
                return;
            }

            if (flow.State == PrologueSliceState.IntroDialogue)
            {
                var node = flow.CurrentDialogue;
                var location = node.LocationId.Replace('-', ' ');
                string context = node.IsNarration ? location : $"{string.Join(", ", node.RightSpeakers)}  •  {location}";
                Panel(flow.CurrentChapter.Title, $"{context}\n{node.Text}", "Enter / Espaço · A (controle)  —  avançar");
                return;
            }

            GUI.Box(new Rect(14, 14, 370, 178), $"{flow.Battle.Title}  •  {flow.Battle.Arena}");
            GUI.Label(new Rect(27, 38, 345, 25), $"{flow.Opponent.Name}   PV {Mathf.CeilToInt(flow.Boss.Health)}/{flow.Boss.MaxHealth}", wrapped);
            for (int i = 0; i < trio.Length; i++)
            {
                var hero = flow.Party.Heroes[i];
                var marker = i == flow.Party.ActiveIndex ? "› " : "   ";
                GUI.Label(new Rect(27, 64 + 26 * i, 345, 25),
                    $"{marker}{flow.Trio[i].Name}   PV {Mathf.CeilToInt(hero.Combat.Health)}  •  Supremo {hero.Combo.Gauge:0}%", wrapped);
            }

            if (flow.State == PrologueSliceState.Victory)
                Panel("Vitória", "O trio sobreviveu ao Ataque ao Bunker.", "Fim da vertical slice");
            else if (flow.State == PrologueSliceState.Defeat)
                Panel("Derrota", "O Esquadrão caiu nesta tentativa.", "Enter · A (controle)  —  tentar a batalha novamente");
            else if (!flow.Party.ActiveHero.Combat.IsStanding)
                Panel("O herói caiu", "Troque para um aliado de pé ou use Levante-se, uma vez por luta.",
                    "Tab / RB: trocar  •  F / A: levantar  •  Enter / Select: desistir se o trio cair");
            else
            {
                var selected = SelectedSkill;
                var technique = selected == null ? "" : $"\nC / →: selecionar  •  E / B: habilidade  •  {selected.DisplayName}";
                Panel("Controles", "WASD / analógico: mover  •  J / X: leve  •  K / Y: pesado  •  Q / LB: guarda/aparo" + technique,
                    "Tab / RB: trocar  •  R / RT: supremo  •  H / ↑: frasco  •  Esc: pular close");
            }
        }

        private void Panel(string title, string message, string action)
        {
            float x = Screen.width * .08f, width = Screen.width * .84f, y = Screen.height - 145;
            GUI.Box(new Rect(x, y, width, 132), title);
            GUI.Label(new Rect(x + 20, y + 29, width - 40, 62), message, wrapped);
            GUI.Label(new Rect(x + 20, y + 98, width - 40, 28), action, wrapped);
        }

        private static float Axis(bool positive, bool negative) => (positive ? 1 : 0) - (negative ? 1 : 0);
    }
}
