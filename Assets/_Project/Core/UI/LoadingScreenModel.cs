using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.UI
{
    public enum LoadingKind { Boot, Battle }

    public sealed class PartyStatusSnapshot
    {
        public PartyStatusSnapshot(int flasks, int flaskCapacity, int level, int points, int souls)
        {
            if (flasks < 0 || flaskCapacity < flasks || level < 1 || points < 0 || souls < 0)
                throw new ArgumentException("Estado do grupo inválido.");
            Flasks = flasks; FlaskCapacity = flaskCapacity; Level = level; Points = points; Souls = souls;
        }

        public int Flasks { get; }
        public int FlaskCapacity { get; }
        public int Level { get; }
        public int Points { get; }
        public int Souls { get; }
    }

    public sealed class LoadingScreenModel
    {
        private readonly (string Title, string Text)[] tips;
        private readonly List<string> bootLog = new List<string>();
        private int tipIndex;

        public LoadingScreenModel(IEnumerable<(string Title, string Text)> tips = null)
        {
            this.tips = (tips ?? new[]
            {
                ("A primeira esquiva", "A primeira esquiva é a que mais protege. Espere antes da próxima."),
                ("Aparada perfeita", "Apare logo antes do impacto para quebrar a guarda."),
                ("Almas e pontos", "Volte a uma fogueira para subir de nível e aprender técnicas."),
                ("Fôlego", "Esquivas seguidas gastam mais estamina e protegem menos.")
            }).ToArray();
        }

        public LoadingKind Kind { get; private set; }
        public PartyStatusSnapshot Party { get; private set; }
        public bool IsOpen { get; private set; }
        public bool Failed { get; private set; }
        public double Progress { get; private set; }
        public string Stage { get; private set; }
        public (string Title, string Text)? Tip => tips.Length == 0 ? null : tips[tipIndex];
        public IReadOnlyList<string> VisibleBootLog => Failed && Kind == LoadingKind.Boot ? bootLog.AsReadOnly() : Array.Empty<string>();

        public void Open(LoadingKind kind, PartyStatusSnapshot party = null)
        {
            if (!Enum.IsDefined(typeof(LoadingKind), kind)) throw new ArgumentOutOfRangeException(nameof(kind));
            Kind = kind; Party = party; Progress = 0; Stage = null; IsOpen = true; Failed = false;
            bootLog.Clear();
        }

        public bool Step(double fraction, string stage = null)
        {
            if (double.IsNaN(fraction) || fraction < 0 || fraction > 1) throw new ArgumentOutOfRangeException(nameof(fraction));
            if (!IsOpen || Failed || fraction < Progress) return false;
            Progress = fraction;
            Stage = stage;
            if (Kind == LoadingKind.Boot && !string.IsNullOrWhiteSpace(stage)) bootLog.Add(stage);
            return true;
        }

        public bool NextTip()
        {
            if (!IsOpen || tips.Length == 0) return false;
            tipIndex = (tipIndex + 1) % tips.Length;
            return true;
        }

        public bool Fail(string message)
        {
            if (!IsOpen || Failed || string.IsNullOrWhiteSpace(message)) return false;
            Failed = true;
            Stage = message;
            if (Kind == LoadingKind.Boot) bootLog.Add(message);
            return true;
        }

        public void Close()
        {
            Progress = Failed ? Progress : 1;
            IsOpen = false;
            Failed = false;
            bootLog.Clear();
        }
    }
}
