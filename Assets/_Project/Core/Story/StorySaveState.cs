using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;
using System.Xml;

namespace VAT.Core.Story
{
    [DataContract]
    public sealed class StorySaveState
    {
        [DataMember(Name = "version", IsRequired = true)] private int version = 1;
        [DataMember(Name = "completedChapters", IsRequired = true)] private List<string> completedChapters = new List<string>();
        [DataMember(Name = "completedObjectives", IsRequired = true)] private List<string> completedObjectives = new List<string>();
        [DataMember(Name = "decisions", IsRequired = true)] private Dictionary<string, string> decisions = new Dictionary<string, string>(StringComparer.Ordinal);
        [DataMember(Name = "flags", IsRequired = true)] private List<string> flags = new List<string>();

        [DataMember(Name = "currentChapterId", IsRequired = true)] public string CurrentChapterId { get; internal set; }
        [DataMember(Name = "currentPhase", IsRequired = true)] public StoryFlowPhase CurrentPhase { get; internal set; }
        public IReadOnlyList<string> CompletedChapters => completedChapters.AsReadOnly();
        public IReadOnlyList<string> CompletedObjectives => completedObjectives.AsReadOnly();
        public IReadOnlyDictionary<string, string> Decisions => new ReadOnlyDictionary<string, string>(decisions);
        public IReadOnlyList<string> Flags => flags.AsReadOnly();

        internal static string ObjectiveKey(string chapterId, string objectiveId) =>
            Uri.EscapeDataString(chapterId) + "/" + Uri.EscapeDataString(objectiveId);

        public bool IsObjectiveComplete(string chapterId, string objectiveId) =>
            completedObjectives.Contains(ObjectiveKey(chapterId, objectiveId));

        internal void CompleteChapter(string id) => completedChapters.Add(id);
        internal void CompleteObjective(string chapterId, string objectiveId)
        {
            var key = ObjectiveKey(chapterId, objectiveId);
            if (!completedObjectives.Contains(key)) completedObjectives.Add(key);
        }

        internal void RecordDecision(string id, StoryDecisionOption option)
        {
            decisions.Add(id, option.Id);
            if (!flags.Contains(option.Flag)) flags.Add(option.Flag);
        }

        public string ToJson()
        {
            using (var bytes = new MemoryStream())
            {
                CreateSerializer().WriteObject(bytes, this);
                return Encoding.UTF8.GetString(bytes.ToArray());
            }
        }

        public static StorySaveState FromJson(string json)
        {
            if (string.IsNullOrWhiteSpace(json)) throw new ArgumentException("The story save JSON is empty.", nameof(json));
            using (var bytes = new MemoryStream(Encoding.UTF8.GetBytes(json)))
            using (var reader = JsonReaderWriterFactory.CreateJsonReader(bytes, XmlDictionaryReaderQuotas.Max))
            {
                StorySaveState save;
                try
                {
                    save = (StorySaveState)CreateSerializer().ReadObject(reader);
                    if (reader.MoveToContent() != XmlNodeType.None)
                        throw new SerializationException("Unexpected content after story save.");
                }
                catch (XmlException ex)
                {
                    throw new SerializationException("Invalid story save JSON.", ex);
                }
                if (save == null || save.version != 1 || !Enum.IsDefined(typeof(StoryFlowPhase), save.CurrentPhase) ||
                    (save.CurrentPhase == StoryFlowPhase.Complete ? save.CurrentChapterId != null :
                        string.IsNullOrWhiteSpace(save.CurrentChapterId)) ||
                    !ValidIds(save.completedChapters) || !ValidIds(save.completedObjectives) || !ValidIds(save.flags) ||
                    save.decisions == null || save.decisions.Any(pair => string.IsNullOrWhiteSpace(pair.Key) ||
                        string.IsNullOrWhiteSpace(pair.Value)))
                    throw new SerializationException("Invalid or unsupported story save.");
                return save;
            }
        }

        private static bool ValidIds(List<string> ids) => ids != null &&
            ids.All(id => !string.IsNullOrWhiteSpace(id)) && ids.Distinct(StringComparer.Ordinal).Count() == ids.Count;

        private static DataContractJsonSerializer CreateSerializer() =>
            new DataContractJsonSerializer(typeof(StorySaveState),
                new DataContractJsonSerializerSettings { UseSimpleDictionaryFormat = true });
    }
}
