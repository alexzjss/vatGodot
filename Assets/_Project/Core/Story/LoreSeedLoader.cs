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
            return new CampaignModel(acts.Select(act => new CampaignAct(act.Id, Required(act.Title),
                act.Chapters.Select(chapter => new CampaignChapter(chapter.Id, Required(chapter.Title),
                    Items(chapter.Dialogue).Select(line => line.ToModel()))), act.Planned)));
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

            public DialogueNode ToModel()
            {
                ValidateIds(LeftSpeakers, id => id);
                ValidateIds(RightSpeakers, id => id);
                return new DialogueNode(LeftSpeakers, RightSpeakers, Required(LocationId), Required(Text),
                    IsNarration, Required(SourceChannel), SourceTimestamp);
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
