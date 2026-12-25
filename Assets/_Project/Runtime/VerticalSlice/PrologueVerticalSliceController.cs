using System;
using System.Linq;
using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.Combat;
using VAT.Core.Story;
using VAT.Core.UI;
using VAT.Runtime.Combat;
using VAT.Runtime.Story;
using VAT.Runtime.UI;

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
        [SerializeField] private MenuCanvasController menus;

        private PrologueSliceFlow flow;
        private HeroActor[] trio;
        private string error;
        private float enemyCooldown;
        private int enemyStrike;
        private bool guardHeld;
        private bool startingFromMenu;
        private bool suppressArenaInput;
        private string startingHero;
        private GUIStyle wrapped;

        private HeroActor Active => trio[flow.Party.ActiveIndex];

        public void ConfigureMenus(MenuCanvasController controller) => menus = controller;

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
            if (menus == null)
            {
                InitializeSlice();
                return;
            }
            stage.SetActive(false);
            arena.SetActive(false);
            menus.LaunchRequested += LaunchFromMenu;
            menus.DefeatActionRequested += RetryFromMenu;
            menus.ScreenChanged += ApplyMenuScreen;
        }

        private void OnDestroy()
        {
            if (menus == null) return;
            menus.LaunchRequested -= LaunchFromMenu;
            menus.DefeatActionRequested -= RetryFromMenu;
            menus.ScreenChanged -= ApplyMenuScreen;
        }

        private bool LaunchFromMenu(CharacterSelection selection)
        {
            if (startingFromMenu || selection.Mode != BattleMode.Story || selection.ChapterId != PrologueSliceFlow.FirstChapterId) return false;
            startingHero = selection.HeroInFocus;
            StartCoroutine(LoadFromMenu(false));
            return true;
        }

        private bool RetryFromMenu(DefeatAction action)
        {
            if (startingFromMenu || action != DefeatAction.Retry || flow?.State != PrologueSliceState.Defeat) return false;
            StartCoroutine(LoadFromMenu(true));
            return true;
        }

        private System.Collections.IEnumerator LoadFromMenu(bool retry)
        {
            startingFromMenu = true;
            var oldHero = retry ? flow.Party.ActiveHero.Combat : null;
            var snapshot = new PartyStatusSnapshot(oldHero?.FlaskCharges ?? 1, oldHero?.MaxFlaskCharges ?? 1,
                menus.Sheet.Level, menus.Inventory.Points, menus.Inventory.Souls);
            menus.OpenLoading(LoadingKind.Battle, snapshot);
            menus.StepLoading(.25, "Preparando o bunker");
            yield return null;
            if (retry)
            {
                flow.Retry();
                StartArena();
            }
            else InitializeSlice();
            if (flow == null) menus.FailLoading(error);
            else
            {
                menus.StepLoading(1, "Pronto");
                yield return new WaitForSecondsRealtime(.6f);
                suppressArenaInput = true;
                menus.FinishLoading(enterGameplay: true);
            }
            startingFromMenu = false;
        }

        private void ApplyMenuScreen(MenuScreen screen)
        {
            if (flow == null) return;
            if (flow.State == PrologueSliceState.BattleActive)
            {
                bool playing = screen == MenuScreen.Gameplay;
                Active.Fighter.enabled = playing;
                enemy.enabled = playing;
                if (playing) suppressArenaInput = true;
            }
            if (screen == MenuScreen.MainMenu)
            {
                dialogue.EndStage();
                stage.SetActive(false);
                arena.SetActive(false);
                flow = null;
            }
        }

        private void InitializeSlice()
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
                arena.SetActive(false);
                error = null;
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
            if (flow == null || (menus != null && menus.Flow.Current != MenuScreen.Gameplay)) return;
            if (suppressArenaInput)
            {
                suppressArenaInput = false;
                return;
            }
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
                EndBattle();
                return;
            }

            bool forfeit = keyboard?.enterKey.wasPressedThisFrame == true || pad?.selectButton.wasPressedThisFrame == true;
            if (forfeit && flow.ForfeitKnockedDownParty())
            {
                EndBattle();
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
            if (keyboard?.rKey.wasPressedThisFrame == true || pad?.rightTrigger.wasPressedThisFrame == true)
                fighter.TryUltimate();
            if (keyboard?.hKey.wasPressedThisFrame == true || pad?.dpad.up.wasPressedThisFrame == true)
                fighter.Combat.TryDrinkFlask();

            TickEnemy(fighter);
            Pose(Active.Visual, fighter.Combat.State, false);
            Pose(enemyVisual, enemy.Combat.State, true);
        }

        private void StartArena()
        {
            dialogue.EndStage();
            stage.SetActive(false);
            if (startingHero != null)
            {
                int index = Array.FindIndex(trio, actor => actor.Id == startingHero);
                if (index > 0) flow.Party.TrySwap(index);
            }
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

        private void EndBattle()
        {
            StopArena();
            if (menus != null) menus.ShowResult(flow.State == PrologueSliceState.Victory, Active.Id, flow.Opponent.Name);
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
            if (menus != null && menus.Flow.Current != MenuScreen.Gameplay) return;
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
                Panel("Vitória", "O trio sobreviveu ao Ataque ao Bunker.",
                    menus == null ? "Fim da vertical slice" : "Esc / B  —  Pausa → Menu principal");
            else if (flow.State == PrologueSliceState.Defeat)
                Panel("Derrota", "O Esquadrão caiu nesta tentativa.", "Enter · A (controle)  —  tentar a batalha novamente");
            else if (!flow.Party.ActiveHero.Combat.IsStanding)
                Panel("O herói caiu", "Troque para um aliado de pé ou use Levante-se, uma vez por luta.",
                    "Tab / RB: trocar  •  F / A: levantar  •  Enter / Select: desistir se o trio cair");
            else
                Panel("Controles", "WASD / analógico: mover  •  J / X: leve  •  K / Y: pesado  •  Q / LB: guarda/aparo",
                    "Tab / RB: trocar  •  R / RT: supremo  •  H / ↑: frasco");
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
