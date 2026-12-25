using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.UI
{
    public enum DefeatAction { Retry, RetryPhase, ReturnToCamp, MainMenu }

    public sealed class GameOverModel
    {
        public const string Title = "FIM DE JOGO";
        public const string TitleColor = "#D95658";
        public const float TitleTilt = 7;
        private IReadOnlyList<DefeatAction> options = Array.Empty<DefeatAction>();

        public bool IsOpen { get; private set; }
        public string PortraitKey { get; private set; }
        public string Opponent { get; private set; }
        public IReadOnlyList<DefeatAction> Options => options;
        public int SelectedIndex { get; private set; }
        public DefeatAction? Selected => IsOpen ? options[SelectedIndex] : null;

        public bool Open(bool victory, string fallenHero, string opponent, bool hasPhase = false, bool canReturnToCamp = false)
        {
            Close();
            if (victory) return false;
            if (!MenuCatalog.Heroes.Any(hero => hero.Id == fallenHero)) return false;
            PortraitKey = "ko_" + fallenHero;
            Opponent = opponent;
            var choices = new List<DefeatAction> { DefeatAction.Retry };
            if (hasPhase) choices.Add(DefeatAction.RetryPhase);
            if (canReturnToCamp) choices.Add(DefeatAction.ReturnToCamp);
            choices.Add(DefeatAction.MainMenu);
            options = choices.AsReadOnly();
            IsOpen = true;
            return true;
        }

        public bool Select(int index)
        {
            if (!IsOpen || index < 0 || index >= options.Count) return false;
            SelectedIndex = index;
            return true;
        }

        public bool Move(int direction) => IsOpen && Select((SelectedIndex + Math.Sign(direction) + options.Count) % options.Count);

        public void Close()
        {
            IsOpen = false;
            SelectedIndex = 0;
            PortraitKey = null;
            Opponent = null;
            options = Array.Empty<DefeatAction>();
        }
    }
}
