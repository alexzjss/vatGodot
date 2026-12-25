using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using VAT.Core.Audio;
using VAT.Core.Combat;
using Xunit;

namespace VAT.Core.Tests
{
    public class AudioTests
    {
        private static readonly string CatalogPath = Path.Combine(AppContext.BaseDirectory, "Audio", "audio_catalog.json");
        private static readonly AudioCatalog Catalog = AudioCatalog.Load(File.ReadAllText(CatalogPath));

        private static string AudioFolder()
        {
            var folder = new DirectoryInfo(AppContext.BaseDirectory);
            while (folder != null && !Directory.Exists(Path.Combine(folder.FullName, "Assets", "_Project", "Audio")))
                folder = folder.Parent;
            return Path.Combine(folder.FullName, "Assets", "_Project", "Audio");
        }

        [Fact]
        public void CatalogAndDiskListExactlyTheSameFiles()
        {
            var root = AudioFolder();
            var onDisk = Directory.EnumerateFiles(root, "*.*", SearchOption.AllDirectories)
                .Where(path => path.EndsWith(".wav") || path.EndsWith(".ogg"))
                .Select(path => Path.GetRelativePath(root, path).Replace('\\', '/'));
            Assert.Equal(onDisk.OrderBy(x => x), Catalog.AllFiles.OrderBy(x => x));
        }

        [Fact]
        public void SfxAreMono48kAndStemsHaveTheSameExactLoop()
        {
            var root = AudioFolder();
            foreach (var file in Catalog.Cues.SelectMany(cue => cue.Files).Distinct())
            {
                var header = File.ReadAllBytes(Path.Combine(root, file)).Take(36).ToArray();
                Assert.Equal(1, BitConverter.ToInt16(header, 22));
                Assert.Equal(48000, BitConverter.ToInt32(header, 24));
            }
            foreach (var layer in Catalog.Music.Layers)
            {
                var bytes = File.ReadAllBytes(Path.Combine(root, layer.File));
                // canais e taxa no cabeçalho Vorbis; total de amostras na última página Ogg
                Assert.Equal(2, bytes[39]);
                Assert.Equal(48000, BitConverter.ToInt32(bytes, 40));
                int page = bytes.Length - 27;
                while (!(bytes[page] == 'O' && bytes[page + 1] == 'g' && bytes[page + 2] == 'g' && bytes[page + 3] == 'S'))
                    page--;
                Assert.Equal(Catalog.Music.LoopSamples, BitConverter.ToInt64(bytes, page + 6));
            }
            var music = Catalog.Music;
            Assert.Equal(music.LoopSamples, Catalog.SampleRate * 60 * music.Bars * music.BeatsPerBar / music.Bpm);
        }

        [Fact]
        public void EveryCueTheCombatCanAskForExists()
        {
            var cues = new List<string>();
            foreach (ComboStrike strike in Enum.GetValues(typeof(ComboStrike)))
                CombatAudioCues.Strike(strike, true, cues);
            foreach (HitResult result in Enum.GetValues(typeof(HitResult)))
            foreach (var bladed in new[] { true, false })
            {
                CombatAudioCues.Hit(result, 30, true, bladed, cues);
                CombatAudioCues.Hit(result, 1, false, bladed, cues);
            }
            foreach (var id in new[] { "shinkai", "thomas", "mikhail", "omega", null })
            {
                var observer = new FighterAudioObserver(id);
                foreach (CombatState state in Enum.GetValues(typeof(CombatState)))
                    observer.Observe(new FighterSnapshot { State = state, HealthFraction = .1f, Drinking = true },
                        2, true, cues);
            }
            SfxCue cue;
            Assert.All(cues, id => Assert.True(Catalog.TryGetCue(id, out cue), id));
        }

        [Fact]
        public void InvalidCatalogsAreRejected()
        {
            var json = File.ReadAllText(CatalogPath);
            Assert.Throws<ArgumentException>(() => AudioCatalog.Load(" "));
            Assert.Throws<SerializationException>(() =>
                AudioCatalog.Load(json.Replace("\"schemaVersion\": 1", "\"schemaVersion\": 2")));
            Assert.Throws<SerializationException>(() =>
                AudioCatalog.Load(json.Replace("\"id\": \"combat.swing.heavy\"", "\"id\": \"combat.swing.light\"")));
        }

        private static void Run(MusicDirector director, float seconds, MusicContext context)
        {
            for (float t = 0; t < seconds - 1e-4f; t += .05f) director.Tick(.05f, context);
        }

        [Fact]
        public void CombatEntersOnTheNextBeat()
        {
            var director = new MusicDirector(96); // um tempo = 0,625 s
            var fight = new MusicContext { InCombat = true };
            director.Tick(.1f, new MusicContext());
            director.Tick(.1f, fight);
            Assert.Equal(MusicState.Exploration, director.State);
            director.Tick(.4f, fight);
            Assert.Equal(MusicState.Exploration, director.State);
            director.Tick(.03f, fight);
            Assert.Equal(MusicState.Combat, director.State);
        }

        [Fact]
        public void RevivalOnTheBenchIsHeardWhenTheHeroReturns()
        {
            var observer = new FighterAudioObserver("thomas");
            observer.Reset(new FighterSnapshot { State = CombatState.Knockdown });
            var back = new FighterSnapshot { State = CombatState.Idle, HealthFraction = .5f, HasRisen = true };
            var cues = new List<string>();
            observer.Observe(back, .1f, true, cues);
            observer.Observe(back, .1f, true, cues);
            Assert.Equal(new[] { "combat.rise" }, cues);
        }

        [Fact]
        public void RetryingFromSilenceAlsoEntersOnTheBeat()
        {
            var director = new MusicDirector(96);
            director.Tick(.1f, new MusicContext { Silenced = true });
            var boss = new MusicContext { InCombat = true, BossFight = true };
            director.Tick(.1f, boss);
            Assert.Equal(MusicState.Silence, director.State);
            director.Tick(.5f, boss);
            Assert.Equal(MusicState.Boss, director.State);
        }

        [Fact]
        public void CombatLingersThenRestsInTensionBeforeExploration()
        {
            var director = new MusicDirector();
            Run(director, 2, new MusicContext { InCombat = true });
            var calm = new MusicContext();
            Run(director, MusicDirector.CombatLingerSeconds - .2f, calm);
            Assert.Equal(MusicState.Combat, director.State);
            Run(director, .4f, calm);
            Assert.Equal(MusicState.Tension, director.State);
            Run(director, MusicDirector.TensionLingerSeconds + .1f, calm);
            Assert.Equal(MusicState.Exploration, director.State);
            Run(director, MusicDirector.FadeOutSeconds + .1f, calm);
            Assert.Equal(1, director.Gain(MusicLayer.Exploration), 3);
            Assert.Equal(0, director.Gain(MusicLayer.Combat), 3);
        }

        [Fact]
        public void LayersFadeSmoothlyAndBossStacksOnCombat()
        {
            var director = new MusicDirector();
            var boss = new MusicContext { InCombat = true, BossFight = true };
            float previous = 0;
            for (int i = 0; i < 60; i++)
            {
                director.Tick(.05f, boss);
                float gain = director.Gain(MusicLayer.Boss);
                Assert.InRange(gain - previous, 0, .11f);
                previous = gain;
            }
            Assert.Equal(MusicState.Boss, director.State);
            Assert.Equal(1, director.Gain(MusicLayer.Boss), 3);
            Assert.True(director.Gain(MusicLayer.Combat) > .9f);

            Run(director, 1, new MusicContext { Silenced = true, InCombat = true });
            Assert.All(Enum.GetValues(typeof(MusicLayer)).Cast<MusicLayer>(), l => Assert.Equal(0, director.Gain(l), 3));
        }

        [Fact]
        public void ThreatRaisesTensionAtOnceAndFlickerDoesNotDropCombat()
        {
            var director = new MusicDirector();
            director.Tick(.05f, new MusicContext { ThreatNearby = true });
            Assert.Equal(MusicState.Tension, director.State);
            var fight = new MusicContext { InCombat = true };
            Run(director, 1, fight);
            for (int i = 0; i < 10; i++)
            {
                Run(director, 3, new MusicContext());
                Run(director, 1, fight);
                Assert.Equal(MusicState.Combat, director.State);
            }
        }

        [Fact]
        public void VoicesRespectCooldownLimitAndNeverRepeatATake()
        {
            SfxCue step, hit;
            Catalog.TryGetCue("foley.step", out step);
            Catalog.TryGetCue("combat.hit.blade", out hit);
            var voices = new SfxVoiceAllocator(32, new Random(1));
            SfxPlay play;
            Assert.True(voices.TryPlay(step, 0, _ => 1, out play));
            Assert.False(voices.TryPlay(step, step.Cooldown / 2, _ => 1, out play));

            string last = null;
            var used = new HashSet<int>();
            for (int i = 1; i <= 40; i++)
            {
                Assert.True(voices.TryPlay(hit, i * .05, _ => 10, out play));
                Assert.NotEqual(last, play.File);
                last = play.File;
                used.Add(play.Voice);
                Assert.InRange(play.Pitch, hit.PitchMin, hit.PitchMax);
                Assert.InRange(play.Volume, hit.Volume * (1 - hit.VolumeJitter) - 1e-5f, hit.Volume);
            }
            Assert.Equal(hit.MaxVoices, used.Count);
        }

        [Fact]
        public void FullPoolStealsOnlyLessImportantVoices()
        {
            SfxCue step, parry, ultimate;
            Catalog.TryGetCue("foley.step", out step);
            Catalog.TryGetCue("combat.guard.parry", out parry);
            Catalog.TryGetCue("ultimate.cast", out ultimate);
            var voices = new SfxVoiceAllocator(1, new Random(1));
            SfxPlay play;
            Assert.True(voices.TryPlay(step, 0, _ => 5, out play));
            Assert.True(voices.TryPlay(parry, .1, _ => 5, out play));
            Assert.False(voices.TryPlay(step, .5, _ => 5, out play));
            Assert.True(voices.TryPlay(ultimate, .6, _ => 5, out play));
            Assert.True(voices.TryPlay(step, 10, _ => 5, out play)); // a voz terminou
        }

        [Fact]
        public void DuckingHoldsStacksAndRecovers()
        {
            var ducker = new Ducker();
            ducker.Hold(DuckReason.Dialogue);
            ducker.Tick(1);
            Assert.Equal(.35f, ducker.Music, 3);
            ducker.Pulse(DuckReason.Ultimate, 1);
            ducker.Tick(.5f);
            Assert.Equal(.3f, ducker.Music, 3);
            ducker.Tick(.5f);
            ducker.Tick(2);
            Assert.Equal(.35f, ducker.Music, 3);
            ducker.Release(DuckReason.Dialogue);
            ducker.Tick(.1f);
            Assert.InRange(ducker.Music, .36f, .99f);
            ducker.Tick(2);
            Assert.Equal(1, ducker.Music, 3);
            Assert.Equal(1, ducker.Sfx, 3);
        }

        [Fact]
        public void ObserverReportsTransitionsOnceAndHeartbeatPulses()
        {
            var observer = new FighterAudioObserver("shinkai");
            var cues = new List<string>();
            var skill = new FighterSnapshot { State = CombatState.Skill, HealthFraction = 1 };
            observer.Observe(skill, .1f, true, cues);
            observer.Observe(skill, .1f, true, cues);
            Assert.Equal(new[] { "skill.lightning" }, cues);

            cues.Clear();
            var hurt = new FighterSnapshot { State = CombatState.Skill, HealthFraction = .2f };
            for (int i = 0; i < 25; i++) observer.Observe(hurt, .1f, true, cues);
            Assert.Equal(3, cues.Count(id => id == "foley.heartbeat"));
        }

        [Fact]
        public void FootstepsFollowDistanceAndIgnoreTeleportsAndAir()
        {
            var steps = new FootstepTracker();
            Assert.Equal(4, Enumerable.Range(0, 60).Count(_ => steps.Move(.092f, 1f / 60, true))); // 5,5 m em 1 s
            Assert.Equal(4, Enumerable.Range(0, 60).Count(_ => steps.Move(.15f, 1f / 60, true))); // 9 m correndo
            Assert.False(steps.Move(50, 1f / 60, true));
            Assert.False(steps.Move(1.5f, .1f, false));
        }
    }
}
