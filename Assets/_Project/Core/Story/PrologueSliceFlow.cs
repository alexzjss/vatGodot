using System;
using System.Collections.Generic;
using System.Linq;
using VAT.Core.Combat;

namespace VAT.Core.Story
{
    public enum PrologueSliceState { IntroDialogue, BattleActive, Victory, Defeat }

    public sealed class PrologueSliceFlow
    {
        public const string FirstChapterId = "prologo-a";

        private readonly (CampaignChapter Chapter, DialogueNode Node)[] intro;
        private int lineIndex;

        public PrologueSliceFlow(CampaignModel campaign, IReadOnlyList<CharacterKitSeed> kits,
            IReadOnlyList<BattleSeed> battles)
        {
            if (campaign == null) throw new ArgumentNullException(nameof(campaign));
            if (kits == null) throw new ArgumentNullException(nameof(kits));
            if (battles == null) throw new ArgumentNullException(nameof(battles));

            var prologues = campaign.Acts.SingleOrDefault(act => act.Id == "prologos");
            intro = prologues?.Chapters.SelectMany(chapter => chapter.Dialogue.Select(node => (chapter, node)))
                .ToArray() ?? Array.Empty<(CampaignChapter, DialogueNode)>();
            if (intro.Length == 0) throw new ArgumentException("No prologue dialogue in the campaign.", nameof(campaign));

            var trio = kits.Where(kit => !kit.IsGuest).ToArray();
            if (trio.Length != 3) throw new ArgumentException("The slice requires three heroes.", nameof(kits));
            Trio = Array.AsReadOnly(trio);
            Battle = battles.FirstOrDefault() ??
                throw new ArgumentException("No first battle in the catalog.", nameof(battles));
            Opponent = Battle.Bosses.Last();
            Party = CreateParty();
            Boss = CreateBoss();
        }

        public PrologueSliceState State { get; private set; } = PrologueSliceState.IntroDialogue;
        public IReadOnlyList<CharacterKitSeed> Trio { get; }
        public BattleSeed Battle { get; }
        public BattleBossSeed Opponent { get; }
        public PartyCombatController Party { get; private set; }
        public CombatStateMachine Boss { get; private set; }
        public CampaignChapter CurrentChapter => State == PrologueSliceState.IntroDialogue ? intro[lineIndex].Chapter : null;
        public DialogueNode CurrentDialogue => State == PrologueSliceState.IntroDialogue ? intro[lineIndex].Node : null;

        public bool AdvanceDialogue()
        {
            if (State != PrologueSliceState.IntroDialogue) return false;
            if (++lineIndex == intro.Length) State = PrologueSliceState.BattleActive;
            return true;
        }

        public void Tick(float seconds)
        {
            if (State != PrologueSliceState.BattleActive) return;
            Party.Tick(seconds);
            Boss.Tick(seconds);
            if (Boss.Health == 0) State = PrologueSliceState.Victory;
            else if (Party.Heroes.All(hero => hero.Combat.State == CombatState.Dead))
                State = PrologueSliceState.Defeat;
        }

        public bool ForfeitKnockedDownParty()
        {
            if (State != PrologueSliceState.BattleActive ||
                !Party.Heroes.All(hero => hero.Combat.State == CombatState.Dead ||
                    hero.Combat.State == CombatState.Knockdown)) return false;
            foreach (var hero in Party.Heroes) hero.Combat.GiveUp();
            State = PrologueSliceState.Defeat;
            return true;
        }

        public bool Retry()
        {
            if (State != PrologueSliceState.Defeat) return false;
            Party = CreateParty();
            Boss = CreateBoss();
            State = PrologueSliceState.BattleActive;
            return true;
        }

        private PartyCombatController CreateParty() =>
            new PartyCombatController(CreateHero(Trio[0]), CreateHero(Trio[1]), CreateHero(Trio[2]));

        private static PartyHero CreateHero(CharacterKitSeed kit) =>
            new PartyHero(kit.Id, new CombatStateMachine(100, 30), new ComboSystem());

        private static CombatStateMachine CreateBoss() => new CombatStateMachine(PartyCombatController.BossHealth(80), 0);
    }
}
