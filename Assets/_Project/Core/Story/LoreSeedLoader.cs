using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;

namespace VAT.Core.Story
{
    public static class LoreSeedLoader
    {
        public static IReadOnlyList<CharacterKitSeed> LoadTrioKitFile(string path) => LoadTrioKitJson(File.ReadAllText(path));
        public static IReadOnlyList<BattleSeed> LoadBattlesFile(string path) => LoadBattlesJson(File.ReadAllText(path));
        public static CampaignModel LoadCampaignFile(string path) => LoadCampaignJson(File.ReadAllText(path));

        public static IReadOnlyList<CharacterKitSeed> LoadTrioKitJson(string json)
        {
            var characters = Read<KitDocument>(json).Characters;
            ValidateIds(characters, character => character.Id);
            foreach (var character in characters) character.Validate();
            return Array.AsReadOnly(characters);
        }

        public static IReadOnlyList<BattleSeed> LoadBattlesJson(string json)
        {
            var battles = Read<BattleDocument>(json).Battles;
            ValidateIds(battles, battle => battle.Id);
            foreach (var battle in battles) battle.Validate();
            return Array.AsReadOnly(battles);
        }

        public static CampaignModel LoadCampaignJson(string json)
        {
            var acts = Read<CampaignDocument>(json).Acts;
            ValidateIds(acts, act => act.Id);
            foreach (var act in acts) ValidateIds(act.Chapters, chapter => chapter.Id);
            ValidateIds(acts.SelectMany(act => act.Chapters).ToArray(), chapter => chapter.Id);
            ValidateIds(acts.SelectMany(act => act.Chapters)
                .SelectMany(chapter => chapter.Decisions ?? Array.Empty<DecisionDocument>()).ToArray(), decision => decision.Id);
            return new CampaignModel(acts.Select(act => new CampaignAct(act.Id, Required(act.Title),
                act.Chapters.Select(chapter => chapter.ToModel()), act.Planned)));
        }

        internal static T[] Items<T>(T[] items) where T : class
        {
            if (items == null || items.Any(item => item == null))
                throw new SerializationException("Invalid lore seed collection.");
            return items;
        }

        internal static string Required(string value)
        {
            if (string.IsNullOrWhiteSpace(value)) throw new SerializationException("Missing lore seed text.");
            return value;
        }

        private static void ValidateIds<T>(T[] items, Func<T, string> selectId) where T : class
        {
            var ids = new HashSet<string>(StringComparer.Ordinal);
            foreach (var item in Items(items))
                if (!ids.Add(Required(selectId(item)))) throw new SerializationException("Duplicate lore seed ID.");
        }

        private static T ReadName<T>(string name) where T : struct, Enum
        {
            if (!Enum.TryParse<T>(name, out var value) || Enum.GetName(typeof(T), value) != name)
                throw new SerializationException("Unknown " + typeof(T).Name + ": " + name);
            return value;
        }

        private static T Read<T>(string json) where T : SeedDocument
        {
            if (string.IsNullOrWhiteSpace(json)) throw new ArgumentException("The lore seed JSON is empty.", nameof(json));
            using (var bytes = new MemoryStream(Encoding.UTF8.GetBytes(json)))
            {
                var document = (T)new DataContractJsonSerializer(typeof(T)).ReadObject(bytes);
                if (document == null || document.SchemaVersion != 1)
                    throw new SerializationException("Unsupported lore seed schema.");
                return document;
            }
        }

        [DataContract]
        private abstract class SeedDocument
        {
            [DataMember(Name = "schemaVersion", IsRequired = true)] public int SchemaVersion { get; set; }
        }

        [DataContract]
        private sealed class KitDocument : SeedDocument
        {
            [DataMember(Name = "characters", IsRequired = true)] public CharacterKitSeed[] Characters { get; set; }
        }

        [DataContract]
        private sealed class BattleDocument : SeedDocument
        {
            [DataMember(Name = "battles", IsRequired = true)] public BattleSeed[] Battles { get; set; }
        }

        [DataContract]
        private sealed class CampaignDocument : SeedDocument
        {
            [DataMember(Name = "acts", IsRequired = true)] public ActDocument[] Acts { get; set; }
        }

        [DataContract]
        private sealed class ActDocument
        {
            [DataMember(Name = "id", IsRequired = true)] public string Id { get; set; }
            [DataMember(Name = "title", IsRequired = true)] public string Title { get; set; }
            [DataMember(Name = "planned", IsRequired = true)] public bool Planned { get; set; }
            [DataMember(Name = "chapters", IsRequired = true)] public ChapterDocument[] Chapters { get; set; }
        }

        [DataContract]
        private sealed class ChapterDocument
        {
            [DataMember(Name = "id", IsRequired = true)] public string Id { get; set; }
            [DataMember(Name = "title", IsRequired = true)] public string Title { get; set; }
            [DataMember(Name = "dialogue", IsRequired = true)] public DialogueDocument[] Dialogue { get; set; }
            [DataMember(Name = "entryCutsceneId")] public string EntryCutsceneId { get; set; }
            [DataMember(Name = "entryLocationId")] public string EntryLocationId { get; set; }
            [DataMember(Name = "entryRequiresArrival")] public bool EntryRequiresArrival { get; set; }
            [DataMember(Name = "battleId")] public string BattleId { get; set; }
            [DataMember(Name = "playableHeroes")] public string[] PlayableHeroes { get; set; }
            [DataMember(Name = "objectives")] public ObjectiveDocument[] Objectives { get; set; }
            [DataMember(Name = "transitions")] public TransitionDocument[] Transitions { get; set; }
            [DataMember(Name = "decisions")] public DecisionDocument[] Decisions { get; set; }

            public CampaignChapter ToModel()
            {
                var heroes = PlayableHeroes ?? Array.Empty<string>();
                var objectives = Objectives ?? Array.Empty<ObjectiveDocument>();
                ValidateIds(heroes, id => id);
                ValidateIds(objectives, objective => objective.Id);
                var transitions = Items(Transitions ?? Array.Empty<TransitionDocument>()).Select(item =>
                    new ChapterTransition(ReadName<StoryFlowPhase>(item.From), ReadName<StoryFlowPhase>(item.To),
                        item.WorldAnchorId, item.SeamlessInWorld, item.RequiresArrival)).ToArray();
                var chapter = new CampaignChapter(Id, Required(Title), Items(Dialogue).Select(line => line.ToModel()),
                    EntryCutsceneId, EntryLocationId, BattleId, heroes, objectives.Select(item =>
                        new ChapterObjective(item.Id, Required(item.Description), ReadName<ChapterObjectiveKind>(item.Kind),
                            Required(item.TargetId), item.WorldAnchorId)), transitions,
                    (Decisions ?? Array.Empty<DecisionDocument>()).Select(item => item.ToModel()), EntryRequiresArrival);

                var phases = new HashSet<StoryFlowPhase>();
                if (transitions.Length == 0) phases.Add(StoryFlowPhase.Dialogue);
                var expected = chapter.EntryPhase;
                foreach (var transition in transitions)
                {
                    if (transition.From != expected || expected == StoryFlowPhase.Complete || !phases.Add(expected) ||
                        ((transition.SeamlessInWorld || transition.RequiresArrival) &&
                            string.IsNullOrWhiteSpace(transition.WorldAnchorId)) ||
                        (transition.RequiresArrival && transition.To != StoryFlowPhase.Battle &&
                            transition.To != StoryFlowPhase.PostBattle))
                        throw new SerializationException("Invalid transition chain in chapter " + Id);
                    expected = transition.To;
                }
                if ((transitions.Length != 0 && expected != StoryFlowPhase.Complete) ||
                    (phases.Contains(StoryFlowPhase.Cutscene) && chapter.EntryPhase != StoryFlowPhase.Cutscene) ||
                    phases.Contains(StoryFlowPhase.Cutscene) != !string.IsNullOrWhiteSpace(EntryCutsceneId) ||
                    phases.Contains(StoryFlowPhase.Battle) != !string.IsNullOrWhiteSpace(BattleId) ||
                    (EntryRequiresArrival && (chapter.EntryPhase != StoryFlowPhase.Cutscene ||
                        string.IsNullOrWhiteSpace(EntryLocationId))) ||
                    (phases.Contains(StoryFlowPhase.Exploration) && string.IsNullOrWhiteSpace(EntryLocationId)) ||
                    chapter.Dialogue.Any(line => !phases.Contains(line.Phase)) ||
                    chapter.Decisions.Any(decision => !phases.Contains(decision.Phase)) ||
                    chapter.Objectives.Any(objective => !phases.Contains(objective.Phase) ||
                        (objective.Kind == ChapterObjectiveKind.Battle && objective.TargetId != BattleId)))
                    throw new SerializationException("Inconsistent story phases or targets in chapter " + Id);
                return chapter;
            }
        }

        [DataContract]
        private sealed class ObjectiveDocument
        {
            [DataMember(Name = "id", IsRequired = true)] public string Id { get; set; }
            [DataMember(Name = "description", IsRequired = true)] public string Description { get; set; }
            [DataMember(Name = "kind", IsRequired = true)] public string Kind { get; set; }
            [DataMember(Name = "targetId", IsRequired = true)] public string TargetId { get; set; }
            [DataMember(Name = "worldAnchorId")] public string WorldAnchorId { get; set; }
        }

        [DataContract]
        private sealed class TransitionDocument
        {
            [DataMember(Name = "from", IsRequired = true)] public string From { get; set; }
            [DataMember(Name = "to", IsRequired = true)] public string To { get; set; }
            [DataMember(Name = "worldAnchorId")] public string WorldAnchorId { get; set; }
            [DataMember(Name = "seamlessInWorld")] public bool SeamlessInWorld { get; set; }
            [DataMember(Name = "requiresArrival")] public bool RequiresArrival { get; set; }
        }

        [DataContract]
        private sealed class DecisionDocument
        {
            [DataMember(Name = "id", IsRequired = true)] public string Id { get; set; }
            [DataMember(Name = "prompt", IsRequired = true)] public string Prompt { get; set; }
            [DataMember(Name = "phase")] public string Phase { get; set; }
            [DataMember(Name = "options", IsRequired = true)] public OptionDocument[] Options { get; set; }

            public StoryDecision ToModel()
            {
                ValidateIds(Options, option => option.Id);
                var phase = Phase == null ? StoryFlowPhase.Dialogue : ReadName<StoryFlowPhase>(Phase);
                if (Options.Length < 2 || (phase != StoryFlowPhase.Dialogue && phase != StoryFlowPhase.PostBattle))
                    throw new SerializationException("Invalid decision " + Id);
                return new StoryDecision(Id, Required(Prompt), Options.Select(option =>
                    new StoryDecisionOption(option.Id, Required(option.Label), Required(option.Flag))), phase);
            }
        }

        [DataContract]
        private sealed class OptionDocument
        {
            [DataMember(Name = "id", IsRequired = true)] public string Id { get; set; }
            [DataMember(Name = "label", IsRequired = true)] public string Label { get; set; }
            [DataMember(Name = "flag", IsRequired = true)] public string Flag { get; set; }
        }

        [DataContract]
        private sealed class DialogueDocument
        {
            [DataMember(IsRequired = true)] public string[] LeftSpeakers { get; set; }
            [DataMember(IsRequired = true)] public string[] RightSpeakers { get; set; }
            [DataMember(IsRequired = true)] public string LocationId { get; set; }
            [DataMember(IsRequired = true)] public string Text { get; set; }
            [DataMember(IsRequired = true)] public bool IsNarration { get; set; }
            [DataMember(IsRequired = true)] public string SourceChannel { get; set; }
            [DataMember] public string SourceTimestamp { get; set; }
            [DataMember] public string ActiveSpeaker { get; set; }
            [DataMember] public string CameraCue { get; set; }
            [DataMember] public string Phase { get; set; }
            [DataMember] public string WorldAnchorId { get; set; }

            public DialogueNode ToModel()
            {
                ValidateIds(LeftSpeakers, id => id);
                ValidateIds(RightSpeakers, id => id);
                var phase = Phase == null ? StoryFlowPhase.Dialogue : ReadName<StoryFlowPhase>(Phase);
                if ((phase != StoryFlowPhase.Dialogue && phase != StoryFlowPhase.PostBattle) ||
                    (ActiveSpeaker != null && (IsNarration ||
                        !(LeftSpeakers.Contains(ActiveSpeaker) || RightSpeakers.Contains(ActiveSpeaker)))))
                    throw new SerializationException("Invalid dialogue stage direction.");
                return new DialogueNode(LeftSpeakers, RightSpeakers, Required(LocationId), Required(Text),
                    IsNarration, Required(SourceChannel), SourceTimestamp, ActiveSpeaker, CameraCue, phase, WorldAnchorId);
            }
        }
    }

    [DataContract]
    public sealed class CharacterKitSeed
    {
        [DataMember(Name = "aliases", IsRequired = true)] private string[] AliasesData { get; set; }
        [DataMember(Name = "weapons", IsRequired = true)] private KitEntrySeed[] WeaponsData { get; set; }
        [DataMember(Name = "skills", IsRequired = true)] private KitEntrySeed[] SkillsData { get; set; }
        [DataMember(Name = "ultimates", IsRequired = true)] private KitEntrySeed[] UltimatesData { get; set; }
        [DataMember(Name = "transformations", IsRequired = true)] private KitEntrySeed[] TransformationsData { get; set; }
        [DataMember(Name = "outfits", IsRequired = true)] private KitEntrySeed[] OutfitsData { get; set; }

        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "name", IsRequired = true)] public string Name { get; private set; }
        [DataMember(Name = "guest", IsRequired = true)] public bool IsGuest { get; private set; }
        public IReadOnlyList<string> Aliases { get; private set; }
        public IReadOnlyList<KitEntrySeed> Weapons { get; private set; }
        public IReadOnlyList<KitEntrySeed> Skills { get; private set; }
        public IReadOnlyList<KitEntrySeed> Ultimates { get; private set; }
        public IReadOnlyList<KitEntrySeed> Transformations { get; private set; }
        public IReadOnlyList<KitEntrySeed> Outfits { get; private set; }

        internal void Validate()
        {
            LoreSeedLoader.Required(Name);
            foreach (var alias in LoreSeedLoader.Items(AliasesData)) LoreSeedLoader.Required(alias);
            Aliases = Array.AsReadOnly(AliasesData);
            Weapons = ReadEntries(WeaponsData);
            Skills = ReadEntries(SkillsData);
            Ultimates = ReadEntries(UltimatesData);
            Transformations = ReadEntries(TransformationsData);
            Outfits = ReadEntries(OutfitsData);
        }

        private static IReadOnlyList<KitEntrySeed> ReadEntries(KitEntrySeed[] entries)
        {
            foreach (var entry in LoreSeedLoader.Items(entries))
            {
                LoreSeedLoader.Required(entry.Name);
                LoreSeedLoader.Required(entry.Description);
                LoreSeedLoader.Required(entry.Source);
            }

            return Array.AsReadOnly(entries);
        }
    }

    [DataContract]
    public sealed class KitEntrySeed
    {
        [DataMember(Name = "name", IsRequired = true)] public string Name { get; private set; }
        [DataMember(Name = "description", IsRequired = true)] public string Description { get; private set; }
        [DataMember(Name = "source", IsRequired = true)] public string Source { get; private set; }
    }

    [DataContract]
    public sealed class BattleSeed
    {
        [DataMember(Name = "bosses", IsRequired = true)] private BattleBossSeed[] BossesData { get; set; }
        [DataMember(Name = "sources", IsRequired = true)] private string[] SourcesData { get; set; }

        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "title", IsRequired = true)] public string Title { get; private set; }
        [DataMember(Name = "arena", IsRequired = true)] public string Arena { get; private set; }
        [DataMember(Name = "phaseCount", IsRequired = true)] public int PhaseCount { get; private set; }
        [DataMember(Name = "mechanics", IsRequired = true)] public string Mechanics { get; private set; }
        [DataMember(Name = "designNote")] public string DesignNote { get; private set; }
        public IReadOnlyList<BattleBossSeed> Bosses { get; private set; }
        public IReadOnlyList<string> Sources { get; private set; }

        internal void Validate()
        {
            LoreSeedLoader.Required(Title);
            LoreSeedLoader.Required(Arena);
            LoreSeedLoader.Required(Mechanics);
            if (PhaseCount < 1 || LoreSeedLoader.Items(BossesData).Length == 0)
                throw new SerializationException("Invalid battle phases or bosses.");
            foreach (var boss in BossesData) LoreSeedLoader.Required(boss.Name);
            foreach (var source in LoreSeedLoader.Items(SourcesData)) LoreSeedLoader.Required(source);
            Bosses = Array.AsReadOnly(BossesData);
            Sources = Array.AsReadOnly(SourcesData);
        }
    }

    [DataContract]
    public sealed class BattleBossSeed
    {
        [DataMember(Name = "name", IsRequired = true)] public string Name { get; private set; }
        [DataMember(Name = "tier", IsRequired = true)] public string Tier { get; private set; }
    }
}
