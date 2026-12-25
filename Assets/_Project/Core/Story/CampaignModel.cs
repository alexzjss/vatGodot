using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;

namespace VAT.Core.Story
{
    public sealed class DialogueNode
    {
        public DialogueNode(IEnumerable<string> leftSpeakers, IEnumerable<string> rightSpeakers,
            string locationId, string text, bool isNarration, string sourceChannel = null,
            string sourceTimestamp = null)
            : this(leftSpeakers, rightSpeakers, locationId, text, isNarration, sourceChannel,
                sourceTimestamp, null, null, StoryFlowPhase.Dialogue) { }

        public DialogueNode(IEnumerable<string> leftSpeakers, IEnumerable<string> rightSpeakers,
            string locationId, string text, bool isNarration, string sourceChannel,
            string sourceTimestamp, string activeSpeaker, string cameraCue, StoryFlowPhase phase,
            string worldAnchorId = null)
        {
            LeftSpeakers = Array.AsReadOnly((leftSpeakers ?? Array.Empty<string>()).ToArray());
            RightSpeakers = Array.AsReadOnly((rightSpeakers ?? Array.Empty<string>()).ToArray());
            LocationId = locationId;
            Text = text ?? throw new ArgumentNullException(nameof(text));
            IsNarration = isNarration;
            SourceChannel = sourceChannel;
            SourceTimestamp = sourceTimestamp;
            ActiveSpeaker = activeSpeaker;
            CameraCue = cameraCue;
            Phase = phase;
            WorldAnchorId = worldAnchorId ?? locationId;
        }

        public IReadOnlyList<string> LeftSpeakers { get; }
        public IReadOnlyList<string> RightSpeakers { get; }
        public string LocationId { get; }
        public string WorldAnchorId { get; }
        public string Text { get; }
        public bool IsNarration { get; }
        public string SourceChannel { get; }
        public string SourceTimestamp { get; }
        public string ActiveSpeaker { get; }
        public string CameraCue { get; }
        public StoryFlowPhase Phase { get; }
    }

    public sealed class CampaignChapter
    {
        public CampaignChapter(string id, string title, IEnumerable<DialogueNode> dialogue)
            : this(id, title, dialogue, null, null, null, null, null, null, null) { }

        public CampaignChapter(string id, string title, IEnumerable<DialogueNode> dialogue,
            string entryCutsceneId, string entryLocationId, string battleId, IEnumerable<string> playableHeroes,
            IEnumerable<ChapterObjective> objectives, IEnumerable<ChapterTransition> transitions,
            IEnumerable<StoryDecision> decisions, bool entryRequiresArrival = false)
        {
            Id = id ?? throw new ArgumentNullException(nameof(id));
            Title = title ?? throw new ArgumentNullException(nameof(title));
            Dialogue = Array.AsReadOnly((dialogue ?? Array.Empty<DialogueNode>()).ToArray());
            EntryCutsceneId = entryCutsceneId;
            EntryLocationId = entryLocationId;
            BattleId = battleId;
            PlayableHeroes = Array.AsReadOnly((playableHeroes ?? Array.Empty<string>()).ToArray());
            Objectives = Array.AsReadOnly((objectives ?? Array.Empty<ChapterObjective>()).ToArray());
            Transitions = Array.AsReadOnly((transitions ?? Array.Empty<ChapterTransition>()).ToArray());
            Decisions = Array.AsReadOnly((decisions ?? Array.Empty<StoryDecision>()).ToArray());
            EntryRequiresArrival = entryRequiresArrival;
        }

        public string Id { get; }
        public string Title { get; }
        public IReadOnlyList<DialogueNode> Dialogue { get; }
        public string EntryCutsceneId { get; }
        public string EntryLocationId { get; }
        public bool EntryRequiresArrival { get; }
        public string BattleId { get; }
        public IReadOnlyList<string> PlayableHeroes { get; }
        public IReadOnlyList<ChapterObjective> Objectives { get; }
        public IReadOnlyList<ChapterTransition> Transitions { get; }
        public IReadOnlyList<StoryDecision> Decisions { get; }

        internal StoryFlowPhase EntryPhase => Transitions.Count == 0 ? StoryFlowPhase.Dialogue : Transitions[0].From;
    }

    public enum StoryFlowPhase { Complete, Cutscene, Dialogue, Exploration, Battle, PostBattle }
    public enum ChapterObjectiveKind { Explore, Dialogue, Battle, Investigate }

    public sealed class ChapterObjective
    {
        public ChapterObjective(string id, string description, ChapterObjectiveKind kind, string targetId,
            string worldAnchorId = null)
        {
            Id = id;
            Description = description;
            Kind = kind;
            TargetId = targetId;
            WorldAnchorId = worldAnchorId;
        }

        public string Id { get; }
        public string Description { get; }
        public ChapterObjectiveKind Kind { get; }
        public string TargetId { get; }
        public string WorldAnchorId { get; }
        public StoryFlowPhase Phase => Kind == ChapterObjectiveKind.Dialogue ? StoryFlowPhase.Dialogue :
            Kind == ChapterObjectiveKind.Battle ? StoryFlowPhase.Battle : StoryFlowPhase.Exploration;
    }

    public sealed class ChapterTransition
    {
        public ChapterTransition(StoryFlowPhase from, StoryFlowPhase to, string worldAnchorId = null,
            bool seamlessInWorld = false, bool requiresArrival = false)
        {
            From = from;
            To = to;
            WorldAnchorId = worldAnchorId;
            SeamlessInWorld = seamlessInWorld;
            RequiresArrival = requiresArrival;
        }

        public StoryFlowPhase From { get; }
        public StoryFlowPhase To { get; }
        public string WorldAnchorId { get; }
        public bool SeamlessInWorld { get; }
        public bool RequiresArrival { get; }
    }

    public sealed class StoryDecision
    {
        public StoryDecision(string id, string prompt, IEnumerable<StoryDecisionOption> options,
            StoryFlowPhase phase = StoryFlowPhase.Dialogue)
        {
            Id = id;
            Prompt = prompt;
            Options = Array.AsReadOnly((options ?? Array.Empty<StoryDecisionOption>()).ToArray());
            Phase = phase;
        }

        public string Id { get; }
        public string Prompt { get; }
        public IReadOnlyList<StoryDecisionOption> Options { get; }
        public StoryFlowPhase Phase { get; }
    }

    public sealed class StoryDecisionOption
    {
        public StoryDecisionOption(string id, string label, string flag)
        {
            Id = id;
            Label = label;
            Flag = flag;
        }

        public string Id { get; }
        public string Label { get; }
        public string Flag { get; }
    }

    public sealed class CampaignAct
    {
        public CampaignAct(string id, string title, IEnumerable<CampaignChapter> chapters, bool isPlanned = false)
        {
            Id = id ?? throw new ArgumentNullException(nameof(id));
            Title = title ?? throw new ArgumentNullException(nameof(title));
            Chapters = Array.AsReadOnly((chapters ?? Array.Empty<CampaignChapter>()).ToArray());
            IsPlanned = isPlanned;
        }

        public string Id { get; }
        public string Title { get; }
        public IReadOnlyList<CampaignChapter> Chapters { get; }
        public bool IsPlanned { get; }
    }

    public sealed class CampaignModel
    {
        private readonly Dictionary<string, int> chapterIndex = new Dictionary<string, int>(StringComparer.Ordinal);
        private int completedCount;

        public CampaignModel(IEnumerable<CampaignAct> acts)
        {
            Acts = Array.AsReadOnly((acts ?? throw new ArgumentNullException(nameof(acts))).ToArray());
            Chapters = Array.AsReadOnly(Acts.SelectMany(act => act.Chapters).ToArray());
            for (var i = 0; i < Chapters.Count; i++) chapterIndex.Add(Chapters[i].Id, i);
        }

        public IReadOnlyList<CampaignAct> Acts { get; }
        public IReadOnlyList<CampaignChapter> Chapters { get; }
        public CampaignChapter NextChapter => completedCount < Chapters.Count ? Chapters[completedCount] : null;

        public bool IsComplete(string id) => chapterIndex.TryGetValue(id, out var index) && index < completedCount;

        public bool TryComplete(string id)
        {
            if (!chapterIndex.TryGetValue(id, out var index) || index != completedCount) return false;
            completedCount++;
            return true;
        }

        public static RosterSeed LoadRosterFile(string path) => LoadRosterJson(File.ReadAllText(path));

        public static RosterSeed LoadRosterJson(string json)
        {
            if (string.IsNullOrWhiteSpace(json)) throw new ArgumentException("The roster JSON is empty.", nameof(json));
            using (var bytes = new MemoryStream(Encoding.UTF8.GetBytes(json)))
            {
                var serializer = new DataContractJsonSerializer(typeof(RosterDocument));
                var document = (RosterDocument)serializer.ReadObject(bytes);
                if (document == null || document.SchemaVersion != 1)
                    throw new SerializationException("Unsupported roster seed schema.");
                return new RosterSeed(document.Heroes, document.Bosses, document.Guests);
            }
        }

        [DataContract]
        private sealed class RosterDocument
        {
            [DataMember(Name = "schemaVersion", IsRequired = true)] public int SchemaVersion { get; set; }
            [DataMember(Name = "heroes", IsRequired = true)] public string[] Heroes { get; set; }
            [DataMember(Name = "bosses", IsRequired = true)] public string[] Bosses { get; set; }
            [DataMember(Name = "guests", IsRequired = true)] public string[] Guests { get; set; }
        }
    }

    public sealed class RosterSeed
    {
        internal RosterSeed(string[] heroes, string[] bosses, string[] guests)
        {
            Heroes = ReadIds(heroes);
            Bosses = ReadIds(bosses);
            Guests = ReadIds(guests);
        }

        public IReadOnlyList<string> Heroes { get; }
        public IReadOnlyList<string> Bosses { get; }
        public IReadOnlyList<string> Guests { get; }

        private static IReadOnlyList<string> ReadIds(string[] ids)
        {
            if (ids == null || ids.Any(string.IsNullOrWhiteSpace) ||
                ids.Distinct(StringComparer.Ordinal).Count() != ids.Length)
                throw new SerializationException("Invalid roster IDs.");
            return Array.AsReadOnly(ids);
        }
    }
}
