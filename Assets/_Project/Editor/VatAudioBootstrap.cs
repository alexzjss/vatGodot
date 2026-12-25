using System.Linq;
using UnityEditor;
using UnityEngine;
using VAT.Core.Audio;
using VAT.Runtime.Audio;
using VAT.Runtime.Combat;
using VAT.Runtime.VerticalSlice;

namespace VAT.Editor
{
    public static class VatAudioBootstrap
    {
        private const string AudioRoot = "Assets/_Project/Audio/";
        private const string CatalogPath = "Assets/_Project/Data/Audio/audio_catalog.json";

        public static void Attach(PrologueVerticalSliceController slice,
            PrologueVerticalSliceController.HeroActor[] heroes, FighterController boss)
        {
            var json = AssetDatabase.LoadAssetAtPath<TextAsset>(CatalogPath);
            if (json == null)
            {
                Debug.LogError($"VAT: catálogo de áudio ausente em {CatalogPath}.");
                return;
            }
            var entries = AudioCatalog.Load(json.text).AllFiles.Select(file => new AudioManager.ClipEntry
                { File = file, Clip = AssetDatabase.LoadAssetAtPath<AudioClip>(AudioRoot + file) }).ToArray();
            var missing = entries.Where(entry => entry.Clip == null).Select(entry => entry.File).ToArray();
            if (missing.Length > 0) Debug.LogError($"VAT: clipes não importados: {string.Join(", ", missing)}");

            var root = new GameObject("Áudio");
            var manager = root.AddComponent<AudioManager>();
            manager.Configure(json, entries);
            var music = root.AddComponent<DynamicMusicController>();
            music.Configure(manager);
            root.AddComponent<VerticalSliceAudio>().Configure(slice, music);

            foreach (var hero in heroes)
            {
                hero.Fighter.gameObject.AddComponent<CombatSfxDriver>().Configure(hero.Id, true, false, true);
                hero.Fighter.gameObject.AddComponent<FootstepSfx>();
            }
            boss.gameObject.AddComponent<CombatSfxDriver>().Configure("omega", false, true, false);
            boss.gameObject.AddComponent<FootstepSfx>();
        }
    }

    public sealed class VatAudioImporter : AssetPostprocessor
    {
        private void OnPreprocessAudio()
        {
            if (!assetPath.StartsWith("Assets/_Project/Audio/")) return;
            var importer = (AudioImporter)assetImporter;
            var settings = importer.defaultSampleSettings;
            bool compressed = assetPath.Contains("/BGM/") || assetPath.Contains("/Ambient/");
            settings.loadType = compressed ? AudioClipLoadType.CompressedInMemory : AudioClipLoadType.DecompressOnLoad;
            settings.compressionFormat = compressed ? AudioCompressionFormat.Vorbis : AudioCompressionFormat.ADPCM;
            settings.quality = 0.75f;
            settings.preloadAudioData = true;
            importer.defaultSampleSettings = settings;
        }
    }
}
