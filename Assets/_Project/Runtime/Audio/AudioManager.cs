using System;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Audio;

namespace VAT.Runtime.Audio
{
    /// <summary>Vozes de efeitos, camadas da trilha, vinhetas e ducking. Os clipes são ligados pelo bootstrap.</summary>
    [DefaultExecutionOrder(-100)]
    [DisallowMultipleComponent]
    public sealed class AudioManager : MonoBehaviour
    {
        [Serializable]
        public struct ClipEntry
        {
            public string File;
            public AudioClip Clip;
        }

        [SerializeField] private TextAsset catalogJson;
        [SerializeField] private ClipEntry[] clips = Array.Empty<ClipEntry>();
        [SerializeField, Range(8, 64)] private int voiceCount = 32;
        [SerializeField] private string ambientCue = "ambient.wind";
        [Range(0, 1)] public float MasterVolume = 1;
        [Range(0, 1)] public float MusicVolume = 0.7f;
        [Range(0, 1)] public float SfxVolume = 1;
        [Range(0, 1)] public float UiVolume = 0.8f;
        [Range(0, 1)] public float AmbientVolume = 0.8f;

        private readonly Dictionary<string, AudioClip> library = new Dictionary<string, AudioClip>(StringComparer.Ordinal);
        private readonly float[] layerGains = new float[4];
        private AudioSource[] voices;
        private SfxCue[] voiceCues;
        private float[] voiceVolumes;
        private AudioSource[] layers;
        private AudioSource stinger;
        private SfxVoiceAllocator allocator;

        public static AudioManager Instance { get; private set; }
        public AudioCatalog Catalog { get; private set; }
        public Ducker Ducker { get; } = new Ducker();
        public double MusicStartTime { get; private set; }

        public void Configure(TextAsset catalog, ClipEntry[] entries)
        {
            catalogJson = catalog;
            clips = entries;
        }

        private void Awake()
        {
            if (Instance != null && Instance != this)
            {
                Destroy(this);
                return;
            }
            if (catalogJson == null)
            {
                Debug.LogError("VAT: AudioManager sem catálogo de áudio.", this);
                enabled = false;
                return;
            }

            Instance = this;
            Catalog = AudioCatalog.Load(catalogJson.text);
            foreach (var entry in clips)
                if (entry.Clip != null) library[entry.File] = entry.Clip;

            allocator = new SfxVoiceAllocator(voiceCount);
            voices = new AudioSource[voiceCount];
            voiceCues = new SfxCue[voiceCount];
            voiceVolumes = new float[voiceCount];
            for (int i = 0; i < voiceCount; i++) voices[i] = CreateSource($"Voz {i:00}", false);

            layers = new AudioSource[Catalog.Music.Layers.Count];
            for (int i = 0; i < layers.Length; i++)
            {
                layers[i] = CreateSource($"Trilha {Catalog.Music.Layers[i].Id}", true);
                layers[i].clip = Clip(Catalog.Music.Layers[i].File);
                layers[i].priority = 0;
                layers[i].volume = 0;
            }
            stinger = CreateSource("Vinheta", false);
            stinger.priority = 0;
        }

        private void Start()
        {
            if (Instance != this) return;
            // todas as camadas começam na mesma amostra e nunca param, só mudam de volume
            MusicStartTime = AudioSettings.dspTime + 0.1;
            foreach (var layer in layers)
                if (layer.clip != null) layer.PlayScheduled(MusicStartTime);
            if (!string.IsNullOrEmpty(ambientCue)) Play(ambientCue);
        }

        private void OnDestroy()
        {
            if (Instance == this) Instance = null;
        }

        private void Update()
        {
            if (Instance != this) return;
            Ducker.Tick(Time.unscaledDeltaTime);
            for (int i = 0; i < voices.Length; i++)
                if (voiceCues[i] != null) voices[i].volume = Volume(voiceCues[i], voiceVolumes[i]);
            float music = MasterVolume * MusicVolume * Ducker.Music;
            for (int i = 0; i < layers.Length; i++) layers[i].volume = layerGains[i] * music;
            // a vinheta toca por cima das camadas e não é abaixada
            stinger.volume = MasterVolume * MusicVolume;
        }

        /// <returns>Voz usada, ou -1 se o cue foi recusado (intervalo mínimo, limite ou vozes ocupadas).</returns>
        public int Play(string cueId, Vector3? position = null, float delay = 0)
        {
            SfxCue cue;
            if (Instance != this || !Catalog.TryGetCue(cueId, out cue)) return -1;
            SfxPlay play;
            if (!allocator.TryPlay(cue, Time.unscaledTimeAsDouble,
                    file => delay + (Clip(file) == null ? 0 : Clip(file).length), out play)) return -1;

            var source = voices[play.Voice];
            source.Stop();
            voiceCues[play.Voice] = cue;
            voiceVolumes[play.Voice] = play.Volume;
            source.clip = Clip(play.File);
            source.loop = cue.Loop;
            source.pitch = play.Pitch;
            source.priority = Mathf.Clamp(255 - cue.Priority * 2, 0, 255);
            source.spatialBlend = cue.Spatial && position.HasValue ? 1 : 0;
            source.transform.position = position ?? transform.position;
            source.volume = Volume(cue, play.Volume);
            if (delay > 0) source.PlayDelayed(delay);
            else source.Play();
            return play.Voice;
        }

        public void PlayUi(string cueId) => Play(cueId);

        public void Stop(int voice)
        {
            if (voice < 0 || voice >= voices.Length) return;
            voices[voice].Stop();
            voiceCues[voice] = null;
            allocator.Free(voice);
        }

        public void SetLayerGain(MusicLayer layer, float gain) => layerGains[(int)layer] = Mathf.Clamp01(gain);

        public void PlayStinger(string id)
        {
            if (Instance != this) return;
            foreach (var track in Catalog.Music.Stingers)
            {
                if (track.Id != id) continue;
                stinger.clip = Clip(track.File);
                stinger.volume = MasterVolume * MusicVolume;
                stinger.Play();
            }
        }

        public void StopStinger()
        {
            if (stinger != null) stinger.Stop();
        }

        private float Volume(SfxCue cue, float volume)
        {
            float bus = cue.Bus == AudioBus.Ui ? UiVolume : cue.Bus == AudioBus.Ambient ? AmbientVolume : SfxVolume;
            float duck = !cue.Duckable ? 1 : cue.Bus == AudioBus.Ambient ? Ducker.Ambient : Ducker.Sfx;
            return volume * bus * duck * MasterVolume;
        }

        private AudioClip Clip(string file)
        {
            AudioClip clip;
            return library.TryGetValue(file, out clip) ? clip : null;
        }

        private AudioSource CreateSource(string label, bool loop)
        {
            var child = new GameObject(label);
            child.transform.SetParent(transform, false);
            var source = child.AddComponent<AudioSource>();
            source.playOnAwake = false;
            source.loop = loop;
            source.spatialBlend = 0;
            source.rolloffMode = AudioRolloffMode.Linear;
            source.minDistance = 4;
            source.maxDistance = 35;
            source.dopplerLevel = 0;
            return source;
        }
    }
}
