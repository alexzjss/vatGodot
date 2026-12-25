using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.Serialization;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;
using UnityEngine.UI;
using VAT.Core.Story;
using VAT.Core.UI;
using VAT.Core.World;
using VAT.Runtime.World;

namespace VAT.Runtime.UI
{
    [DefaultExecutionOrder(-100)]
    [DisallowMultipleComponent]
    public sealed class MenuCanvasController : MonoBehaviour
    {
        [Serializable]
        public sealed class Panel
        {
            public MenuScreen Screen;
            public CanvasGroup Group;
        }

        [Serializable]
        public sealed class Artwork
        {
            public string Id;
            public Texture2D Texture;
        }

        [Serializable]
        public sealed class CampDestination
        {
            public string Id;
            public Transform Spawn;
        }

        [SerializeField] private Panel[] panels = Array.Empty<Panel>();
        [SerializeField] private Artwork[] art = Array.Empty<Artwork>();
        [SerializeField] private MenuPreviewStage preview;
        [SerializeField] private Font font;
        [SerializeField] private TextAsset campaignSeed, rosterSeed;
        [SerializeField] private OpenWorldPlayerController worldPlayer;
        [SerializeField] private CampDestination[] campDestinations = Array.Empty<CampDestination>();
        private readonly Dictionary<string, Texture2D> atmospheres = new Dictionary<string, Texture2D>();
        private readonly Dictionary<MenuScreen, CanvasGroup> pageGroups = new Dictionary<MenuScreen, CanvasGroup>();
        private readonly Dictionary<string, Texture2D> textures = new Dictionary<string, Texture2D>();
        private static readonly string[] Stages = { "patio", "bunker", "ruinas" };
        private static readonly string[] PrimaryFoes = { "cronos", "omega", "trovao" };
        private CharacterSheetView sheetView;
        private CampSmithyView campView;
        private LoadingScreenView loadingView;
        private GameOverView defeatView;
        private CampaignModel campaign;
        private IReadOnlyList<string> foes = PrimaryFoes;
        private CanvasGroup active;
        private RawImage heroFrame, heroFallback;
        private Text notice;
        private float titleElapsed;
        private int titleHero;
        private bool titleSwapped;
        private Text selectHeroLabel;
        private RawImage titleGlow;
        private MenuScreen lastRendered;
        private static PartyStatusSnapshot EmptyParty => new PartyStatusSnapshot(1, 1, 1, 0, 0);

        public MenuFlowController Flow { get; } = new MenuFlowController();
        public MenuInventory Inventory { get; } = new MenuInventory();
        public CharacterSheetModel Sheet { get; private set; }
        public CampAndSmithyModel Camp { get; private set; }
        public LoadingScreenModel Loading { get; } = new LoadingScreenModel();
        public GameOverModel GameOver { get; } = new GameOverModel();
        public TacticalMapModel Map { get; private set; }
        public bool ReducedMotion { get; private set; }

        public event Action<MenuScreen> ScreenChanged;
        public event Func<CharacterSelection, bool> LaunchRequested;
        public event Func<DefeatAction, bool> DefeatActionRequested;
        public event Action<string> FastTraveled;

        internal MenuUi Ui { get; private set; }
        internal StencilIconView Icons { get; private set; }

        public void Configure(Panel[] pages, Artwork[] artwork, MenuPreviewStage stage, Font textFont,
            TextAsset campaignData, TextAsset rosterData, OpenWorldPlayerController player = null)
        {
            panels = pages; art = artwork; preview = stage; font = textFont;
            campaignSeed = campaignData; rosterSeed = rosterData;
            worldPlayer = player;
        }

        private void Awake()
        {
            foreach (var panel in panels)
                if (panel?.Group != null)
                {
                    pageGroups.Add(panel.Screen, panel.Group);
                    panel.Group.gameObject.SetActive(false);
                }
            foreach (var entry in art)
                if (entry?.Texture != null && !string.IsNullOrWhiteSpace(entry.Id)) textures[entry.Id] = entry.Texture;
            if (font == null) font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            Ui = new MenuUi(font);
            var registry = StencilIconRegistry.CreateDefault();
            Icons = new StencilIconView(registry);
            Sheet = new CharacterSheetModel(Inventory);
            BindWorld(worldPlayer);
            sheetView = new CharacterSheetView(this);
            campView = new CampSmithyView(this);
            loadingView = new LoadingScreenView(this);
            defeatView = new GameOverView(this);
            Flow.Selection.PickGesture += PickGesture;
        }

        private System.Collections.IEnumerator Start()
        {
            OpenLoading(LoadingKind.Boot, EmptyParty);
            StepLoading(.2, "Inicializando interface");
            yield return null;
            try
            {
                if (campaignSeed != null) campaign = LoreSeedLoader.LoadCampaignJson(campaignSeed.text);
                StepLoading(.55, "Carregando capítulos");
                if (rosterSeed != null)
                    foes = CampaignModel.LoadRosterJson(rosterSeed.text).Bosses.Where(id => id != "dummy").ToArray();
                StepLoading(.85, "Preparando o elenco");
            }
            catch (Exception ex) when (ex is SerializationException || ex is ArgumentException)
            {
                FailLoading(ex.Message);
                yield break;
            }
            yield return new WaitForSecondsRealtime(.6f);
            FinishLoading();
        }

        private void Update()
        {
            if (Keyboard.current?.escapeKey.wasPressedThisFrame == true || Gamepad.current?.buttonEast.wasPressedThisFrame == true)
                Back();
            if (active != null && active.alpha < 1)
                active.alpha = Mathf.MoveTowards(active.alpha, 1, Time.unscaledDeltaTime * 6.2f);
            if (Flow.Current == MenuScreen.Loading) loadingView.Animate();
            if (Flow.Current != MenuScreen.Title || ReducedMotion) return;
            titleElapsed += Time.unscaledDeltaTime;
            const float rest = 5, flash = .8f;
            float phase = (titleElapsed - rest) / flash;
            if (titleGlow != null)
                titleGlow.color = new Color(1, .93f, .77f, Mathf.Sin(Mathf.Clamp01(phase) * Mathf.PI) * .82f);
            if (phase >= .5 && !titleSwapped)
            {
                titleHero = (titleHero + 1) % MenuCatalog.Heroes.Count;
                ChangeHeroPreview(MenuCatalog.Heroes[titleHero].Id, SheetPose.AtEase, back: true);
                titleSwapped = true;
            }
            if (phase >= 1) { titleElapsed = 0; titleSwapped = false; }
        }

        public void BindWorld(OpenWorldPlayerController player)
        {
            if (worldPlayer != null && worldPlayer != player) worldPlayer.SetMenuInputBlocked(false);
            worldPlayer = player;
            Camp = new CampAndSmithyModel(player == null ? new OpenWorldState() : player.State, Inventory);
            Map = player == null ? new TacticalMapModel() : player.Map;
            if (player != null) player.SetMenuInputBlocked(!Flow.RequiresPointerLock);
        }

        public void SetCampaignCompleted(bool completed)
        {
            Flow.CampaignCompleted = completed;
            if (Flow.Current == MenuScreen.MainMenu) Render();
        }

        public void EnterGameplay()
        {
            Flow.Reset(MenuScreen.Gameplay);
            Render();
        }

        public void ShowTitle()
        {
            Flow.Reset(MenuScreen.Title);
            Render();
        }

        public bool OpenCampfire(string campId, bool hasForge)
        {
            if (!Camp.OpenCampfire(campId, hasForge)) return false;
            Flow.Lend(MenuScreen.Camp);
            Render();
            return true;
        }

        public void OpenAnvil()
        {
            Camp.OpenStandalone(CampAccess.Anvil, CampTab.Smithy);
            Flow.Lend(MenuScreen.Camp);
            Render();
        }

        public void OpenLoading(LoadingKind kind, PartyStatusSnapshot party = null)
        {
            Loading.Open(kind, party ?? new PartyStatusSnapshot(1, 1, Sheet.Level, Inventory.Points, Inventory.Souls));
            if (Flow.Current != MenuScreen.Loading) Flow.Lend(MenuScreen.Loading);
            Render();
        }

        public bool StepLoading(double progress, string stage = null)
        {
            if (!Loading.Step(progress, stage)) return false;
            loadingView.Refresh();
            return true;
        }

        public void FailLoading(string error)
        {
            if (Loading.Fail(error)) loadingView.Refresh();
        }

        public void FinishLoading(bool enterGameplay = false)
        {
            if (!Loading.IsOpen || Loading.Failed) return;
            Loading.Close();
            if (enterGameplay) Flow.Reset(MenuScreen.Gameplay);
            else Flow.ReturnFromLend();
            Render();
        }

        internal void DismissFailedLoading()
        {
            if (!Loading.Failed) return;
            Loading.Close();
            Flow.ReturnFromLend();
            Render();
        }

        public bool ShowResult(bool victory, string fallenHero, string opponent, bool hasPhase = false, bool canReturnToCamp = false)
        {
            if (victory || !GameOver.Open(false, fallenHero, opponent, hasPhase, canReturnToCamp)) return false;
            Flow.Reset(MenuScreen.GameOver);
            Render();
            return true;
        }

        public void Back()
        {
            switch (Flow.Current)
            {
                case MenuScreen.Gameplay: Flow.Go(MenuScreen.Pause); break;
                case MenuScreen.Loading: DismissFailedLoading(); return;
                case MenuScreen.GameOver: return;
                case MenuScreen.CharacterSheet when Sheet.Inward(): Render(); return;
                default: if (!Flow.Back()) return; break;
            }
            Render();
        }

        internal void OpenCampCharacter(string heroId)
        {
            Sheet.Open(Camp.ShowsTabs ? SheetAccess.Campfire : SheetAccess.PauseViewOnly, preferredHero: heroId);
            Flow.Lend(MenuScreen.CharacterSheet);
            Render();
        }

        internal void TryTravel(string id)
        {
            if (!Camp.CanFastTravel(id)) return;
            bool traveled;
            if (worldPlayer != null)
            {
                var destination = Array.Find(campDestinations, camp => camp?.Id == id);
                traveled = destination != null && worldPlayer.TryFastTravel(id, destination.Spawn);
            }
            else traveled = Camp.TryFastTravel(id);
            if (!traveled) return;
            FastTraveled?.Invoke(id);
            Back();
        }

        internal string CampLabel(string id) => id != null && Map.Pins.TryGetValue(id, out var pin) ? pin.Label : id ?? "Fogueira";

        internal void LaunchSelection()
        {
            bool accepted = LaunchRequested?.GetInvocationList().Cast<Func<CharacterSelection, bool>>()
                .Any(handler => handler(Flow.Selection)) == true;
            if (!accepted && notice != null) notice.text = "Este modo ainda não tem cena conectada.";
        }

        internal void ChooseDefeat(DefeatAction choice)
        {
            if (choice == DefeatAction.MainMenu)
            {
                GameOver.Close();
                ReturnToMainMenu();
                return;
            }
            bool accepted = DefeatActionRequested?.GetInvocationList().Cast<Func<DefeatAction, bool>>()
                .Any(handler => handler(choice)) == true;
            if (accepted) GameOver.Close();
            else if (notice != null) notice.text = "A ação não está disponível nesta cena.";
        }

        private void ReturnToMainMenu()
        {
            Flow.ReturnToMainMenu();
            Render();
        }

        internal Texture2D Art(string id) => id != null && textures.TryGetValue(id, out var texture) ? texture : null;

        internal Texture2D Atmosphere(string id)
        {
            if (atmospheres.TryGetValue(id, out var texture)) return texture;
            var hero = MenuCatalog.Heroes.FirstOrDefault(profile => profile.Id == id);
            var accent = MenuUi.Hex(hero?.GalaxyAccent ?? (id switch
            {
                "camp" => "#486B71", "map" => "#52766B", "title" => "#E9C998", "defeat" => "#6F3642", "main" => "#AB845A",
                "bunker" => "#577F9D", "ruinas" => "#746580", _ => "#50648A"
            }));
            texture = MenuArtwork.Atmosphere(accent, id == "title" || id == "map" || id == "patio" || id == "bunker" || id == "ruinas");
            atmospheres.Add(id, texture);
            return texture;
        }

        internal RawImage Icon(Transform parent, string id, bool selected, float l, float b, float r, float t, bool silhouette = false)
        {
            var icon = Ui.Art(parent, null, l, b, r, t);
            var image = icon.gameObject.AddComponent<AspectRatioFitter>();
            image.aspectMode = AspectRatioFitter.AspectMode.FitInParent;
            image.aspectRatio = 1;
            Icons.Show(icon, id, selected, silhouette);
            return icon;
        }

        internal RawImage HeroArt(Transform root, string hero, SheetPose pose, float l, float b, float r, float t,
            string item = null, bool back = false)
        {
            var slot = MenuUi.Rect(root, "Vitrine do personagem", l, b, r, t);
            heroFallback = Ui.Art(slot, null, .07f, 0, .93f, 1);
            var fit = heroFallback.gameObject.AddComponent<AspectRatioFitter>();
            fit.aspectMode = AspectRatioFitter.AspectMode.FitInParent;
            heroFrame = Ui.Art(slot, null, 0, 0, 1, 1);
            var framing = heroFrame.gameObject.AddComponent<AspectRatioFitter>();
            framing.aspectMode = AspectRatioFitter.AspectMode.FitInParent;
            framing.aspectRatio = .75f;
            ChangeHeroPreview(hero, pose, item, heroFrame, back);
            return heroFrame;
        }

        internal void ChangeHeroPreview(string hero, SheetPose pose, string item = null, RawImage target = null, bool back = false)
        {
            target = target == null ? heroFrame : target;
            if (target == null || heroFallback == null) return;
            bool live = preview != null && preview.Show(hero, pose, back, ReducedMotion, item);
            target.enabled = live;
            target.texture = live ? preview.Frame : null;
            var still = Art(hero);
            heroFallback.enabled = !live && still != null;
            heroFallback.texture = still;
            if (still != null) heroFallback.GetComponent<AspectRatioFitter>().aspectRatio = (float)still.width / still.height;
        }

        internal void Render()
        {
            var current = Flow.Current;
            var selected = EventSystem.current?.currentSelectedGameObject;
            string previousFocus = current == lastRendered && selected != null ? selected.name : null;
            lastRendered = current;
            if (active != null)
            {
                active.gameObject.SetActive(false);
                MenuUi.Clear(active.transform);
            }
            active = null;
            notice = null;
            heroFrame = heroFallback = null;
            titleGlow = null;
            preview?.Hide();
            Ui.ResetFocus();
            bool locked = Flow.RequiresPointerLock;
            if (worldPlayer != null) worldPlayer.SetMenuInputBlocked(!locked);
            Cursor.lockState = locked ? CursorLockMode.Locked : CursorLockMode.None;
            Cursor.visible = !locked;
            if (pageGroups.TryGetValue(current, out var panel))
            {
                active = panel;
                panel.gameObject.SetActive(true);
                panel.alpha = ReducedMotion || current == MenuScreen.Loading || previousFocus != null ? 1 : 0;
                var root = panel.transform;
                MenuUi.Surface(root, "Base ardósia", MenuUi.Slate, 0, 0, 1, 1).raycastTarget = true;
                switch (current)
                {
                    case MenuScreen.Title: DrawTitle(root); break;
                    case MenuScreen.MainMenu: DrawMain(root); break;
                    case MenuScreen.Story: DrawStory(root); break;
                    case MenuScreen.CharacterSelect: DrawSelection(root); break;
                    case MenuScreen.CharacterSheet: sheetView.Draw(root); break;
                    case MenuScreen.Camp: campView.Draw(root); break;
                    case MenuScreen.Loading: loadingView.Draw(root); break;
                    case MenuScreen.GameOver: defeatView.Draw(root); break;
                    case MenuScreen.Pause: DrawPause(root); break;
                    case MenuScreen.Controls: DrawControls(root); break;
                    case MenuScreen.Options: DrawOptions(root); break;
                    case MenuScreen.Epilogue: DrawEpilogue(root); break;
                }
                notice = Ui.Label(root, "", 19, MenuUi.Gold, .052f, .006f, .947f, .044f, TextAnchor.MiddleCenter);
                var focusName = previousFocus ?? (current == MenuScreen.CharacterSelect ? Flow.Selection.HeroInFocus : null);
                var focus = focusName == null ? null : root.GetComponentsInChildren<Button>()
                    .FirstOrDefault(button => button.interactable && button.name == focusName);
                focus ??= Ui.FirstButton;
                if (EventSystem.current != null && focus != null && focus.gameObject.activeInHierarchy)
                    EventSystem.current.SetSelectedGameObject(focus.gameObject);
            }
            ScreenChanged?.Invoke(current);
        }

        private void Go(MenuScreen screen)
        {
            Flow.Go(screen);
            Render();
        }

        private void DrawTitle(Transform root)
        {
            titleElapsed = 0;
            titleSwapped = false;
            Ui.Art(root, Atmosphere("title"), 0, 0, 1, 1, false);
            HeroArt(root, MenuCatalog.Heroes[titleHero].Id, SheetPose.AtEase, .25f, .04f, .75f, .82f, back: true);
            titleGlow = Ui.Art(root, Texture2D.whiteTexture, 0, 0, 1, 1, false);
            titleGlow.color = Color.clear;
            Ui.Art(root, Art("logo"), .235f, .68f, .735f, .955f);
            Ui.Label(root, "◆   V Í N C U L O S   A L É M   D O   T E M P O   ◆", 19, MenuUi.Ivory, .19f, .22f, .81f, .281f,
                TextAnchor.MiddleCenter);
            Ui.Button(root, "Pressione para começar", () => Go(MenuScreen.MainMenu), .352f, .09f, .648f, .169f, true);
        }

        private void DrawMain(Transform root)
        {
            Ui.Art(root, Atmosphere("main"), 0, 0, 1, 1, false);
            for (int i = 0; i < 4; i++)
            {
                var line = MenuUi.Surface(root, "Pincelada", new Color(.94f, .84f, .65f, .115f),
                    .026f, .15f + i * .18f, .59f, .155f + i * .18f);
                line.rectTransform.localRotation = Quaternion.Euler(0, 0, 11 + i * 4);
            }
            Ui.Art(root, Art("trio"), .018f, .04f, .665f, .98f);
            MenuUi.Surface(root, "Coluna de navegação", new Color(.06f, .09f, .15f, .83f), .64f, 0, 1, 1);
            MenuUi.Surface(root, "Filete dourado", MenuUi.Gold, .639f, .10f, .641f, .88f);
            Ui.Art(root, Art("logo"), .695f, .765f, .952f, .954f);
            Ui.Label(root, "◆    JORNADA    ◆", 20, MenuUi.Gold, .698f, .704f, .945f, .76f);
            var arrows = new List<Text>();
            for (int i = 0; i < Flow.MainOptions.Count; i++)
            {
                var option = Flow.MainOptions[i];
                int index = i;
                float top = .686f - i * .079f;
                var button = Ui.Button(root, MainCaption(option), () =>
                {
                    if (!Flow.Choose(option)) return;
                    if (option == MainMenuOption.Characters) Sheet.Open(SheetAccess.Armory);
                    Render();
                }, .695f, top - .067f, .948f, top, focus: () =>
                {
                    for (int n = 0; n < arrows.Count; n++) arrows[n].enabled = index == n;
                });
                var arrow = Ui.Label(button.transform, "›", 33, MenuUi.Gold, .03f, 0, .15f, 1, TextAnchor.MiddleCenter);
                arrow.enabled = i == 0;
                arrows.Add(arrow);
                var text = button.GetComponentInChildren<Text>();
                text.fontStyle = FontStyle.Italic;
                text.alignment = TextAnchor.MiddleLeft;
                text.rectTransform.anchorMin = new Vector2(.17f, .02f);
            }
            Ui.Button(root, "Voltar ao título", Back, .722f, .052f, .946f, .118f);
            Ui.Label(root, "NATUREZA   /   ESQUADRÃO", 19, MenuUi.Ivory, .053f, .037f, .57f, .095f);
        }

        private void DrawStory(Transform root)
        {
            Ui.Art(root, Atmosphere("main"), 0, 0, 1, 1, false);
            Ui.Header(root, "JORNADA   /   CAMPANHA", "História");
            var chapters = campaign?.Chapters ?? Array.Empty<CampaignChapter>();
            var list = Ui.Scroll(root, chapters.Count, 7, .056f, .16f, .606f, .76f);
            var card = MenuUi.Surface(root, "Capítulo em foco", MenuUi.Slate, .632f, .16f, .946f, .76f).rectTransform;
            var title = Ui.Label(card, "Crônicas do Esquadrão", 30, MenuUi.Gold, .07f, .78f, .95f, .96f);
            var details = Ui.Label(card, chapters.Count == 0 ? "Não há capítulos carregados." : "", 22, MenuUi.Ivory,
                .07f, .18f, .94f, .77f, TextAnchor.UpperLeft);
            for (int i = 0; i < chapters.Count; i++)
            {
                var chapter = chapters[i];
                var act = campaign.Acts.First(candidate => candidate.Chapters.Contains(chapter));
                float top = 1 - i / (float)Mathf.Max(7, chapters.Count);
                var titleText = (campaign.IsComplete(chapter.Id) ? "✓  " : "") + chapter.Title;
                void Focus()
                {
                    title.text = act.Title;
                    details.text = chapter.Dialogue.FirstOrDefault()?.Text ?? "Capítulo em produção.";
                }
                Ui.Button(list, titleText, () =>
                {
                    Flow.Selection.Begin(BattleMode.Story, "omega", "bunker", chapter.Id,
                        fixedTrio: chapter.Id == PrologueSliceFlow.FirstChapterId);
                    Go(MenuScreen.CharacterSelect);
                }, .008f, top - .92f / Mathf.Max(7, chapters.Count), .994f, top,
                    enabled: !act.IsPlanned && chapter.Dialogue.Count > 0, focus: Focus);
                if (i == 0) Focus();
            }
            Ui.Button(root, "Explorar", () =>
            {
                Flow.Selection.Begin(BattleMode.Exploration, null, "patio");
                Go(MenuScreen.CharacterSelect);
            }, .63f, .052f, .795f, .116f);
            Ui.Button(root, "Voltar", Back, .803f, .052f, .947f, .116f);
        }

        private void DrawSelection(Transform root)
        {
            var selection = Flow.Selection;
            Ui.Art(root, Atmosphere(selection.Stage), 0, 0, 1, 1, false);
            MenuUi.Surface(root, "Névoa da arena", new Color(.05f, .08f, .14f, .53f), 0, 0, 1, 1);
            Ui.Header(root, ModeCaption(selection.Mode), "Escolha o Esquadrão");
            var foil = MenuUi.Surface(root, "Adversário e cenário", MenuUi.Slate, .71f, .15f, .944f, .777f).rectTransform;
            Ui.Art(foil, Art(selection.Foe), .04f, .27f, .96f, .79f);
            Ui.Label(foil, selection.Foe == null ? "Exploração" : FoeCaption(selection.Foe), 30, MenuUi.Gold, .075f, .825f, .925f, .956f);
            Ui.Label(foil, "Cenário   /   " + StageCaption(selection.Stage), 20, MenuUi.Ivory, .075f, .18f, .93f, .29f);
            HeroArt(root, selection.HeroInFocus, SheetPose.AtEase, .263f, .118f, .699f, .802f);
            selectHeroLabel = Ui.Label(root, "", 32, MenuUi.Ivory, .259f, .12f, .706f, .235f, TextAnchor.MiddleCenter);
            for (int i = 0; i < MenuCatalog.Heroes.Count; i++)
            {
                var hero = MenuCatalog.Heroes[i];
                float top = .76f - i * .115f;
                var included = selection.Team.Contains(hero.Id);
                var button = Ui.Button(root, (included ? "◆  " : "◇  ") + hero.Name, () =>
                {
                    if (selection.HasFixedTrio) selection.FocusHero(hero.Id);
                    else
                    {
                        selection.ToggleHero(hero.Id);
                        Render();
                    }
                }, .055f, top - .092f, .255f, top, included && !selection.HasFixedTrio, focus: () => selection.FocusHero(hero.Id));
                button.name = hero.Id;
            }
            if (selection.CanPickFoeAndStage)
            {
                Ui.Button(foil, "Trocar adversário", () =>
                {
                    if (foes.Count == 0) return;
                    var index = Array.IndexOf(foes.ToArray(), selection.Foe);
                    var next = foes[(index + 1) % foes.Count];
                    selection.TrySetFoe(next, next == "omega" ? "bunker" : "patio");
                    Render();
                }, .07f, .082f, .93f, .171f, enabled: foes.Count > 0);
                Ui.Button(foil, "Trocar cenário", () =>
                {
                    var index = Array.IndexOf(Stages, selection.Stage);
                    selection.TrySetStage(Stages[(index + 1) % Stages.Length]);
                    Render();
                }, .07f, .001f, .93f, .081f);
            }
            Ui.Label(root, selection.HasFixedTrio ? "Trio fixo • escolha quem começa" :
                $"Formação   {selection.Team.Count}/{selection.TeamLimit}", 21, MenuUi.Ivory, .06f, .294f, .258f, .399f);
            Ui.Button(root, "Voltar", Back, .058f, .055f, .205f, .119f);
            Ui.Button(root, "Equipamentos", () =>
            {
                Sheet.Open(SheetAccess.PreBattle, selection.Team, selection.HeroInFocus);
                Go(MenuScreen.CharacterSheet);
            }, .74f, .054f, .947f, .12f, true);
            PickGesture(selection.HeroInFocus);
        }

        private void PickGesture(string hero)
        {
            if (Flow.Current != MenuScreen.CharacterSelect) return;
            ChangeHeroPreview(hero, SheetPose.ShowWeapon, MenuCatalog.For(hero, ItemKind.Weapon).First().Id);
            if (!ReducedMotion) preview?.Gesture(hero);
            if (selectHeroLabel != null) selectHeroLabel.text = MenuCatalog.Heroes.First(profile => profile.Id == hero).Name;
        }

        private void DrawPause(Transform root)
        {
            Ui.Header(root, "INTERVALO", "Pausa");
            Ui.Button(root, "Continuar", Back, .07f, .64f, .41f, .733f, true);
            Ui.Button(root, "Ver equipamento", () =>
            {
                Sheet.Open(SheetAccess.PauseViewOnly);
                Flow.Lend(MenuScreen.CharacterSheet);
                Render();
            }, .07f, .534f, .41f, .627f);
            Ui.Button(root, "Mapa", () => OpenPauseCamp(CampTab.Map), .07f, .427f, .41f, .520f);
            Ui.Button(root, "Mochila", () => OpenPauseCamp(CampTab.Bag), .07f, .321f, .41f, .414f);
            Ui.Button(root, "Controles", () => Lend(MenuScreen.Controls), .07f, .214f, .41f, .307f);
            Ui.Button(root, "Opções", () => Lend(MenuScreen.Options), .07f, .108f, .41f, .201f);
            Ui.Button(root, "Menu principal", ReturnToMainMenu, .59f, .108f, .93f, .201f);
        }

        private void OpenPauseCamp(CampTab page)
        {
            Camp.OpenStandalone(CampAccess.Pause, page);
            Lend(MenuScreen.Camp);
        }

        private void Lend(MenuScreen screen)
        {
            Flow.Lend(screen);
            Render();
        }

        private void DrawControls(Transform root)
        {
            DrawCommon(root, "Controles");
            var card = MenuUi.Surface(root, "Comandos", MenuUi.CardColor, .062f, .17f, .64f, .746f).rectTransform;
            Ui.Label(card, "TECLADO  /  CONTROLE", 23, MenuUi.Gold, .07f, .81f, .93f, .953f);
            Ui.Label(card, "WASD / Analógico   •   Mover\nJ / X   •   Ataque leve      K / Y   •   Ataque pesado\nQ / LB   •   Guarda e aparo\nTab / RB   •   Trocar herói\nR / RT   •   Supremo      H / ↑   •   Frasco\nEsc / B   •   Voltar ou pausar",
                27, MenuUi.Ivory, .07f, .13f, .935f, .79f);
        }

        private void DrawOptions(Transform root)
        {
            DrawCommon(root, "Opções");
            var card = MenuUi.Surface(root, "Preferências", MenuUi.CardColor, .062f, .19f, .62f, .737f).rectTransform;
            Ui.Label(card, "ACESSIBILIDADE", 23, MenuUi.Gold, .07f, .76f, .93f, .91f);
            Ui.Button(card, "Reduzir movimento  ·  " + (ReducedMotion ? "Sim" : "Não"),
                () => { ReducedMotion = !ReducedMotion; Render(); }, .07f, .48f, .93f, .69f, ReducedMotion);
            Ui.Button(card, "Áudio  ·  " + (AudioListener.volume > 0 ? "Ligado" : "Silenciado"),
                () => { AudioListener.volume = AudioListener.volume > 0 ? 0 : 1; Render(); }, .07f, .19f, .93f, .40f);
        }

        private void DrawEpilogue(Transform root)
        {
            DrawCommon(root, "O fim");
            Ui.Label(root, "A jornada permanece nos vínculos que ficaram.", 29, MenuUi.Ivory, .063f, .42f, .62f, .69f);
        }

        private void DrawCommon(Transform root, string title)
        {
            Ui.Art(root, Atmosphere("main"), 0, 0, 1, 1, false);
            Ui.Header(root, "VÍNCULOS ALÉM DO TEMPO", title);
            HeroArt(root, "shinkai", SheetPose.AtEase, .65f, .08f, .977f, .808f, back: true);
            Ui.Button(root, "Voltar", Back, .79f, .058f, .945f, .12f);
        }

        private void OnDestroy()
        {
            Flow.Selection.PickGesture -= PickGesture;
            if (worldPlayer != null) worldPlayer.SetMenuInputBlocked(false);
            Icons?.Dispose();
            foreach (var texture in atmospheres.Values) Destroy(texture);
        }

        private static string MainCaption(MainMenuOption option) => option switch
        {
            MainMenuOption.Story => "História", MainMenuOption.Duel => "Duelo", MainMenuOption.Training => "Treino",
            MainMenuOption.Characters => "Personagens", MainMenuOption.Controls => "Controles", MainMenuOption.Options => "Opções", _ => "O fim"
        };

        private static string ModeCaption(BattleMode mode) => mode switch
        {
            BattleMode.Story => "HISTÓRIA", BattleMode.Training => "TREINO", BattleMode.Exploration => "EXPLORAÇÃO", _ => "DUELO"
        };

        private static string FoeCaption(string id) => id switch
        {
            "omega" => "Ômega", "cronos" => "Cronos", "trovao" => "Trovão", "dummy" => "Boneco de treino",
            _ => id.Length == 0 ? "" : char.ToUpperInvariant(id[0]) + id.Substring(1)
        };

        private static string StageCaption(string id) => id switch
        {
            "bunker" => "Bunker do Esquadrão", "ruinas" => "Pátio em ruínas", _ => "Pátio de treino"
        };
    }
}
