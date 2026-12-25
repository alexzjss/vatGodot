using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.UI
{
    public enum MenuScreen { Gameplay, Title, MainMenu, Story, CharacterSelect, CharacterSheet, Camp, Loading, GameOver, Pause, Controls, Options, Epilogue }
    public enum MainMenuOption { Story, Duel, Training, Characters, Controls, Options, Epilogue }
    public enum BattleMode { Story, Duel, Training, Exploration }

    public sealed class MenuFlowController
    {
        private readonly Stack<MenuScreen> history = new Stack<MenuScreen>();
        private readonly Stack<(MenuScreen Screen, int Depth)> loans = new Stack<(MenuScreen, int)>();

        public MenuScreen Current { get; private set; } = MenuScreen.Title;
        public bool RequiresPointerLock => Current == MenuScreen.Gameplay;
        public bool IsLent => loans.Count > 0;
        public bool CampaignCompleted { get; set; }
        public CharacterSelection Selection { get; } = new CharacterSelection();
        public IReadOnlyList<MainMenuOption> MainOptions => Array.AsReadOnly(
            Enum.GetValues(typeof(MainMenuOption)).Cast<MainMenuOption>()
                .Where(option => CampaignCompleted || option != MainMenuOption.Epilogue).ToArray());

        public void Go(MenuScreen screen)
        {
            if (!Enum.IsDefined(typeof(MenuScreen), screen)) throw new ArgumentOutOfRangeException(nameof(screen));
            if (screen == Current) return;
            history.Push(Current);
            Current = screen;
        }

        public void Reset(MenuScreen screen)
        {
            if (!Enum.IsDefined(typeof(MenuScreen), screen)) throw new ArgumentOutOfRangeException(nameof(screen));
            history.Clear();
            loans.Clear();
            Current = screen;
        }

        public bool Back()
        {
            if (loans.Count > 0 && history.Count == loans.Peek().Depth) return ReturnFromLend();
            if (history.Count == 0) return false;
            Current = history.Pop();
            return true;
        }

        public void ReturnToMainMenu()
        {
            Reset(MenuScreen.Title);
            Go(MenuScreen.MainMenu);
        }

        public void Lend(MenuScreen screen)
        {
            if (!Enum.IsDefined(typeof(MenuScreen), screen)) throw new ArgumentOutOfRangeException(nameof(screen));
            loans.Push((Current, history.Count));
            Current = screen;
        }

        public bool ReturnFromLend()
        {
            if (loans.Count == 0) return false;
            var loan = loans.Pop();
            while (history.Count > loan.Depth) history.Pop();
            Current = loan.Screen;
            return true;
        }

        public bool Choose(MainMenuOption option)
        {
            if (Current != MenuScreen.MainMenu || !MainOptions.Contains(option)) return false;
            switch (option)
            {
                case MainMenuOption.Story: Go(MenuScreen.Story); break;
                case MainMenuOption.Duel:
                    Selection.Begin(BattleMode.Duel, "cronos", "patio");
                    Go(MenuScreen.CharacterSelect);
                    break;
                case MainMenuOption.Training:
                    Selection.Begin(BattleMode.Training, "dummy", "patio");
                    Go(MenuScreen.CharacterSelect);
                    break;
                case MainMenuOption.Characters: Go(MenuScreen.CharacterSheet); break;
                case MainMenuOption.Controls: Go(MenuScreen.Controls); break;
                case MainMenuOption.Options: Go(MenuScreen.Options); break;
                case MainMenuOption.Epilogue: Go(MenuScreen.Epilogue); break;
            }
            return true;
        }
    }

    public sealed class CharacterSelection
    {
        private readonly List<string> team = new List<string>();

        public CharacterSelection()
        {
            Team = team.AsReadOnly();
            Begin(BattleMode.Duel, "cronos", "patio");
        }

        public BattleMode Mode { get; private set; }
        public string ChapterId { get; private set; }
        public IReadOnlyList<string> Team { get; }
        public string HeroInFocus { get; private set; }
        public string Foe { get; private set; }
        public string Stage { get; private set; }
        public bool CanPickFoeAndStage => Mode == BattleMode.Duel;
        public bool HasFixedTrio { get; private set; }
        public int TeamLimit => Mode == BattleMode.Duel || Mode == BattleMode.Training ? 1 : 3;
        public event Action<string> PickGesture;

        public void Begin(BattleMode mode, string foe, string stage, string chapterId = null, bool fixedTrio = false)
        {
            if (!Enum.IsDefined(typeof(BattleMode), mode)) throw new ArgumentOutOfRangeException(nameof(mode));
            if (string.IsNullOrWhiteSpace(stage) ||
                (mode != BattleMode.Training && mode != BattleMode.Exploration && string.IsNullOrWhiteSpace(foe)))
                throw new ArgumentException("A seleção requer cenário e, quando aplicável, adversário.");
            if (fixedTrio && mode != BattleMode.Story)
                throw new ArgumentException("O trio fixo se aplica apenas à História.", nameof(fixedTrio));
            Mode = mode;
            ChapterId = chapterId;
            HasFixedTrio = fixedTrio;
            Foe = mode == BattleMode.Training ? "dummy" : mode == BattleMode.Exploration ? null : foe;
            Stage = stage;
            team.Clear();
            HeroInFocus = MenuCatalog.Heroes[0].Id;
            if (HasFixedTrio) team.AddRange(MenuCatalog.Heroes.Select(hero => hero.Id));
            else team.Add(HeroInFocus);
        }

        public bool FocusHero(string id)
        {
            if (!MenuCatalog.Heroes.Any(hero => hero.Id == id)) return false;
            if (HeroInFocus == id) return true;
            HeroInFocus = id;
            PickGesture?.Invoke(id);
            return true;
        }

        public bool ToggleHero(string id)
        {
            if (HasFixedTrio || !FocusHero(id)) return false;
            if (team.Contains(id)) return team.Count > 1 && team.Remove(id);
            if (TeamLimit == 1) team.Clear();
            if (team.Count == TeamLimit) return false;
            team.Add(id);
            return true;
        }

        public bool TrySetFoe(string foe, string defaultStage)
        {
            if (!CanPickFoeAndStage || string.IsNullOrWhiteSpace(foe) || string.IsNullOrWhiteSpace(defaultStage)) return false;
            Foe = foe;
            Stage = defaultStage;
            return true;
        }

        public bool TrySetStage(string stage)
        {
            if (!CanPickFoeAndStage || string.IsNullOrWhiteSpace(stage)) return false;
            Stage = stage;
            return true;
        }
    }
}
