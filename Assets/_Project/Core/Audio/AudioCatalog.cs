using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using System.Runtime.Serialization.Json;
using System.Text;

namespace VAT.Core.Audio
{
    public enum AudioBus { Sfx, Ui, Ambient }

    [DataContract]
    public sealed class SfxCue
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "bus", IsRequired = true)] private string BusName { get; set; }
        [DataMember(Name = "files", IsRequired = true)] private string[] FileData { get; set; }
        [DataMember(Name = "priority", IsRequired = true)] public int Priority { get; private set; }
        [DataMember(Name = "volume", IsRequired = true)] public float Volume { get; private set; }
        [DataMember(Name = "volumeJitter", IsRequired = true)] public float VolumeJitter { get; private set; }
        [DataMember(Name = "pitchMin", IsRequired = true)] public float PitchMin { get; private set; }
        [DataMember(Name = "pitchMax", IsRequired = true)] public float PitchMax { get; private set; }
        [DataMember(Name = "maxVoices", IsRequired = true)] public int MaxVoices { get; private set; }
        [DataMember(Name = "cooldown", IsRequired = true)] public float Cooldown { get; private set; }
        [DataMember(Name = "loop", IsRequired = true)] public bool Loop { get; private set; }
        [DataMember(Name = "spatial", IsRequired = true)] public bool Spatial { get; private set; }
        [DataMember(Name = "duckable", IsRequired = true)] public bool Duckable { get; private set; }

        public AudioBus Bus { get; private set; }
        public IReadOnlyList<string> Files { get; private set; }

        internal void Validate()
        {
            AudioBus bus;
            if (string.IsNullOrWhiteSpace(Id) || !Enum.TryParse(BusName, true, out bus))
                throw new SerializationException("Invalid audio cue ID or bus.");
            if (FileData == null || FileData.Length == 0 || FileData.Any(string.IsNullOrWhiteSpace))
                throw new SerializationException($"Cue {Id} has no files.");
            if (MaxVoices < 1 || Cooldown < 0 || Volume < 0 || Volume > 1 || VolumeJitter < 0 || VolumeJitter > 1 ||
                PitchMin <= 0 || PitchMax < PitchMin)
                throw new SerializationException($"Cue {Id} has invalid values.");
            Bus = bus;
            Files = Array.AsReadOnly(FileData);
        }
    }

    [DataContract]
    public sealed class MusicFile
    {
        [DataMember(Name = "id", IsRequired = true)] public string Id { get; private set; }
        [DataMember(Name = "file", IsRequired = true)] public string File { get; private set; }
    }

    [DataContract]
    public sealed class MusicSet
    {
        [DataMember(Name = "bpm", IsRequired = true)] public int Bpm { get; private set; }
        [DataMember(Name = "beatsPerBar", IsRequired = true)] public int BeatsPerBar { get; private set; }
        [DataMember(Name = "bars", IsRequired = true)] public int Bars { get; private set; }
        [DataMember(Name = "loopSamples", IsRequired = true)] public int LoopSamples { get; private set; }
        [DataMember(Name = "layers", IsRequired = true)] private MusicFile[] LayerData { get; set; }
        [DataMember(Name = "stingers", IsRequired = true)] private MusicFile[] StingerData { get; set; }

        public IReadOnlyList<MusicFile> Layers { get; private set; }
        public IReadOnlyList<MusicFile> Stingers { get; private set; }

        public MusicFile Layer(MusicLayer layer) => Layers[(int)layer];

        internal void Validate()
        {
            if (Bpm <= 0 || BeatsPerBar <= 0 || Bars <= 0 || LoopSamples <= 0 || LayerData == null || StingerData == null)
                throw new SerializationException("Invalid music set.");
            var names = Enum.GetNames(typeof(MusicLayer));
            // camadas na ordem de MusicLayer
            Layers = Array.AsReadOnly(names.Select(name => LayerData.Single(layer =>
                string.Equals(layer.Id, name, StringComparison.OrdinalIgnoreCase))).ToArray());
            Stingers = Array.AsReadOnly(StingerData);
        }
    }

    [DataContract]
    public sealed class AudioCatalog
    {
        private Dictionary<string, SfxCue> index;

        [DataMember(Name = "schemaVersion", IsRequired = true)] private int SchemaVersion { get; set; }
        [DataMember(Name = "sampleRate", IsRequired = true)] public int SampleRate { get; private set; }
        [DataMember(Name = "music", IsRequired = true)] public MusicSet Music { get; private set; }
        [DataMember(Name = "cues", IsRequired = true)] private SfxCue[] CueData { get; set; }

        public IReadOnlyList<SfxCue> Cues { get; private set; }

        /// <summary>Todos os arquivos, relativos à pasta de áudio.</summary>
        public IEnumerable<string> AllFiles => Music.Layers.Concat(Music.Stingers).Select(track => track.File)
            .Concat(Cues.SelectMany(cue => cue.Files)).Distinct();

        public bool TryGetCue(string id, out SfxCue cue) => index.TryGetValue(id ?? string.Empty, out cue);

        public static AudioCatalog Load(string json)
        {
            if (string.IsNullOrWhiteSpace(json)) throw new ArgumentException("The audio catalog is empty.", nameof(json));
            using (var bytes = new MemoryStream(Encoding.UTF8.GetBytes(json)))
            {
                var catalog = (AudioCatalog)new DataContractJsonSerializer(typeof(AudioCatalog)).ReadObject(bytes);
                if (catalog == null || catalog.SchemaVersion != 1 || catalog.Music == null || catalog.CueData == null)
                    throw new SerializationException("Unsupported audio catalog.");
                catalog.Music.Validate();
                catalog.index = new Dictionary<string, SfxCue>(StringComparer.Ordinal);
                foreach (var cue in catalog.CueData)
                {
                    cue.Validate();
                    if (catalog.index.ContainsKey(cue.Id)) throw new SerializationException("Duplicate cue ID.");
                    catalog.index.Add(cue.Id, cue);
                }
                catalog.Cues = Array.AsReadOnly(catalog.CueData);
                return catalog;
            }
        }
    }
}
