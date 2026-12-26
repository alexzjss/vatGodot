using System;
using System.Collections.Generic;
using System.Linq;
using VAT.Core.Skills;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class SkillCatalogTests
    {
        private static readonly string[] SharedIds =
        {
            "mundo_do_tsukuyomi", "soco_da_dualidade", "lamina_da_irmandade", "ataque_de_trio"
        };

        public static IEnumerable<object[]> AllIds() => SkillCatalog.All.Select(spec => new object[] { spec.Id });

        [Theory]
        [InlineData(SkillCharacterId.Shinkai, "lamina_de_indra manto_da_tempestade passo_trovejante cintilacao absorver_carga descarga disparo_eletrico raijin raijin_superior mil_trovoes forma_dourada_caca_relampago forma_dourada_azrael punho_do_dragao kai mundo_do_tsukuyomi ataque_de_trio")]
        [InlineData(SkillCharacterId.Thomas, "chute_doentio inconsciencia esquiva_doentia suplex clareza shukoudan soco_de_aura rastro_venenoso veias_verdes abraco_corrosivo soco_doentio enbu exzeram disarmare clymutare mundo_do_tsukuyomi soco_da_dualidade lamina_da_irmandade ataque_de_trio")]
        [InlineData(SkillCharacterId.Mikhail, "passo_do_cao_de_caca dente_de_leao lamina_de_vento corrente_de_vento tentaculo_de_vento wakaze wakaze_criogenico canhao_de_aura canhao_de_aura_gelido campo_de_dente_de_leao spin tornado_cinetico genjutsu empurrao salto_de_ventania forma_prateada_alice forma_prateada_soco_de_tornado eakatta mundo_do_tsukuyomi soco_da_dualidade lamina_da_irmandade ataque_de_trio")]
        [InlineData(SkillCharacterId.Kaiser, "passo_da_alvorada lamina_solar graca_do_sol cruz_do_sol_nascente leao_de_fogo")]
        public void IncludesTheApprovedRosterForEveryCharacter(SkillCharacterId character, string ids)
        {
            var skills = SkillCatalog.GetForCharacter(character);
            Assert.Equal(ids.Split(' ').OrderBy(id => id), skills.Select(spec => spec.Id).OrderBy(id => id));
            Assert.All(skills, spec => Assert.Same(SkillCatalog.GetById(spec.Id), spec));
        }

        [Fact]
        public void CatalogUsesOneInstancePerSkillIncludingSharedSkills()
        {
            Assert.Equal(56, SkillCatalog.All.Count);
            Assert.Equal(56, SkillCatalog.All.Select(spec => spec.Id).Distinct(StringComparer.Ordinal).Count());
            Assert.Equal(SharedIds.OrderBy(id => id), SkillCatalog.GetShared().Select(spec => spec.Id).OrderBy(id => id));
            Assert.All(SkillCatalog.All, spec =>
            {
                Assert.True(SkillCatalog.TryGetById(spec.Id, out var result));
                Assert.Same(spec, result);
                Assert.Equal(spec.Characters.Count > 1, spec.IsShared);
                Assert.Equal(spec.Characters.Count, spec.Characters.Distinct().Count());
                Assert.Contains(spec.PrimaryCharacter, spec.Characters);
            });
        }

        [Fact]
        public void MissingIdsAndUnknownCharactersHaveNoMatch()
        {
            Assert.False(SkillCatalog.TryGetById(null, out var missing));
            Assert.Null(missing);
            Assert.False(SkillCatalog.TryGetById("", out missing));
            Assert.Null(missing);
            Assert.Throws<KeyNotFoundException>(() => SkillCatalog.GetById("sem_habilidade"));
            Assert.Empty(SkillCatalog.GetForCharacter((SkillCharacterId)(-1)));
        }

        [Theory]
        [MemberData(nameof(AllIds))]
        public void EverySkillDefinesContinuousPhasesAndValidCancelWindow(string id)
        {
            var spec = SkillCatalog.GetById(id);
            Assert.False(string.IsNullOrWhiteSpace(spec.DisplayName));
            Assert.False(string.IsNullOrWhiteSpace(spec.AnimeInspiration));
            Assert.False(string.IsNullOrWhiteSpace(spec.VisualConcept));
            Assert.InRange(spec.EnergyCost, 0, 100);
            Assert.True(spec.CooldownSeconds >= 0);
            Assert.Equal(Enum.GetValues<SkillPhaseType>(), spec.Phases.Select(phase => phase.PhaseType));

            float t = 0;
            foreach (var phase in spec.Phases)
            {
                Assert.Equal(t, phase.StartSeconds, 4);
                Assert.True(phase.DurationSeconds > 0);
                Assert.Same(phase, spec.PhaseAt(phase.StartSeconds));
                t += phase.DurationSeconds;
            }

            Assert.Equal(t, spec.TotalDurationSeconds, 4);
            Assert.InRange(spec.CancelWindow.StartSeconds, spec.Phases[3].StartSeconds, t);
            Assert.InRange(spec.CancelWindow.EndSeconds, spec.CancelWindow.StartSeconds, t);
            Assert.True(spec.CancelWindow.Contains(spec.CancelWindow.StartSeconds));
            Assert.False(spec.CancelWindow.Contains(spec.CancelWindow.StartSeconds - .01f));
            Assert.False(spec.CancelWindow.Contains(spec.CancelWindow.EndSeconds + .01f));
            Assert.True(spec.CancelWindow.AllowsDodgeCancel);
            Assert.Equal(spec.Category != SkillCategory.Ultimate, spec.CancelWindow.AllowsSkillCancel);
        }

        [Theory]
        [MemberData(nameof(AllIds))]
        public void EverySkillHasOrderedBoundedCuesAndValidCamera(string id)
        {
            var spec = SkillCatalog.GetById(id);
            var duration = spec.TotalDurationSeconds;
            var active = spec.Phases[1];
            Assert.Contains(spec.Events, cue => cue.Kind == TimelineEventKind.Vfx);
            Assert.Contains(spec.Events, cue => cue.Kind == TimelineEventKind.Sfx);
            Assert.Equal(spec.Events.OrderBy(cue => cue.TimeSeconds), spec.Events);
            Assert.All(spec.Events, cue =>
            {
                Assert.False(string.IsNullOrWhiteSpace(cue.Tag));
                Assert.InRange(cue.TimeSeconds, 0, duration);
                Assert.InRange(cue.Intensity, 0, 1);
                Assert.InRange(cue.DurationSeconds, 0, duration);
                Assert.True(cue.TimeSeconds + cue.DurationSeconds <= duration + .0001f);
            });

            var hits = spec.Events.Where(cue => cue.Kind == TimelineEventKind.HitStop).ToArray();
            Assert.Equal(spec.HitStopSeconds > 0, hits.Length > 0);
            Assert.True(spec.HitStopSeconds >= 0);
            if (spec.Category == SkillCategory.Ultimate || spec.Category == SkillCategory.TeamCombo)
            {
                Assert.True(spec.IsSpecial);
                Assert.True(spec.HitStopSeconds > 0);
            }
            foreach (var hit in hits)
            {
                Assert.InRange(hit.TimeSeconds, active.StartSeconds, active.EndSeconds);
                Assert.InRange(hit.DurationSeconds, .001f, spec.HitStopSeconds);
                Assert.Contains(spec.Events, cue => cue.Kind == TimelineEventKind.DamageBox &&
                    cue.TimeSeconds == hit.TimeSeconds && cue.Tag == hit.Tag);
                Assert.Contains(spec.Keyframes.Keyframes, frame =>
                    Math.Abs(frame.TimeNormalized * duration - hit.TimeSeconds) < .0001f);
            }
            if (hits.Length > 0) Assert.Equal(spec.HitStopSeconds, hits.Max(hit => hit.DurationSeconds));

            var camera = spec.Events.Where(cue => cue.Kind == TimelineEventKind.CameraCut);
            if (spec.IsSpecial)
            {
                var cut = Assert.Single(camera);
                Assert.Equal(CameraCutStyle.DramaticCloseUp, spec.Camera.Style);
                Assert.Equal(1.2f, spec.Camera.CloseUpSeconds);
                Assert.InRange(spec.Camera.ArenaDarkenAlpha, .01f, 1);
                Assert.InRange(spec.Camera.FovOverride, 10, 60);
                Assert.True(spec.Camera.Skippable);
                Assert.Equal(spec.Camera.CloseUpSeconds, cut.DurationSeconds);
                Assert.Equal(spec.Camera.ArenaDarkenAlpha, cut.Intensity);
            }
            else
            {
                Assert.Empty(camera);
                Assert.Equal(CameraCutStyle.None, spec.Camera.Style);
                Assert.Equal(0, spec.Camera.CloseUpSeconds);
            }
        }

        [Theory]
        [InlineData("tentaculo_de_vento", 3)]
        [InlineData("mil_trovoes", 6)]
        [InlineData("forma_dourada_azrael", 6)]
        [InlineData("cruz_do_sol_nascente", 2)]
        [InlineData("passo_da_alvorada", 2)]
        public void MultiStrikeSkillsHaveDistinctDamageBeats(string id, int count)
        {
            var spec = SkillCatalog.GetById(id);
            var damage = spec.Events.Where(cue => cue.Kind == TimelineEventKind.DamageBox).ToArray();
            Assert.Equal(count, damage.Length);
            Assert.Equal(count, damage.Select(cue => cue.Tag).Distinct().Count());
            Assert.Equal(count, damage.Select(cue => cue.TimeSeconds).Distinct().Count());
        }

        [Theory]
        [MemberData(nameof(AllIds))]
        public void KeyframesAndInterpolationsStayWithinAnatomicalBounds(string id)
        {
            var timeline = SkillCatalog.GetById(id).Keyframes;
            var frames = timeline.Keyframes;
            var limits = HumanoidJointLimits.Default;
            Assert.True(frames.Count >= 4);
            Assert.Equal(0, frames[0].TimeNormalized);
            Assert.Equal(1, frames[frames.Count - 1].TimeNormalized);
            Assert.True(timeline.AllPosesValid(limits));
            Assert.Equal(frames[0].Pose, timeline.Sample(-1));
            Assert.Equal(frames[frames.Count - 1].Pose, timeline.Sample(2));
            foreach (var frame in frames)
            {
                Assert.False(string.IsNullOrWhiteSpace(frame.Label));
                Assert.Equal(frame.Pose.SpinePitch, timeline.Sample(frame.TimeNormalized).SpinePitch, 4);
            }
            for (var i = 0; i <= 128; i++) Assert.True(limits.ValidatePose(timeline.Sample(i / 128f)));
        }

        [Fact]
        public void SamplesUseSmoothInterpolationAndRejectMalformedTimelines()
        {
            var frames = new[]
            {
                new SkillKeyframe(0, "zero", Pose(0)), new SkillKeyframe(.5f, "meio", Pose(40)),
                new SkillKeyframe(.75f, "saída", Pose(20)), new SkillKeyframe(1, "fim", Pose(0))
            };
            var timeline = new SkillKeyframeTimeline(frames);
            Assert.Equal(6.25f, timeline.Sample(.125f).SpinePitch);
            Assert.Equal(20, timeline.Sample(.25f).SpinePitch);
            Assert.Equal(33.75f, timeline.Sample(.375f).SpinePitch);
            Assert.Throws<ArgumentOutOfRangeException>(() => timeline.Sample(float.NaN));
            Assert.Throws<ArgumentNullException>(() => new SkillKeyframeTimeline(null));
            Assert.Throws<ArgumentException>(() => new SkillKeyframeTimeline(Array.Empty<SkillKeyframe>()));
            Assert.Throws<ArgumentException>(() => new SkillKeyframeTimeline(frames.Reverse()));
            Assert.Throws<ArgumentException>(() => new SkillKeyframeTimeline(new[] { frames[0], frames[1], frames[1], frames[3] }));
            Assert.False(HumanoidJointLimits.Default.ValidatePose(Pose(46)));
            Assert.False(HumanoidJointLimits.Default.ValidatePose(Pose(float.NaN)));
        }

        [Theory]
        [MemberData(nameof(AllIds))]
        public void RootMotionStartsAtOriginAndReturnsToGround(string id)
        {
            var spec = SkillCatalog.GetById(id);
            var root = spec.RootMotion;
            Assert.Equal((0f, 0f, 0f), spec.SampleRootMotion(0));
            Assert.Equal((root.LateralMeters, 0f, root.ForwardMeters), spec.SampleRootMotion(spec.TotalDurationSeconds));
            Assert.True(root.PeakVelocityMps >= 0);
            var active = spec.Phases[1];
            var midpoint = spec.SampleRootMotion(active.StartSeconds + active.DurationSeconds * .5f);
            Assert.Equal(root.VerticalMeters, midpoint.Y, 4);
            var beforeMidpoint = spec.SampleRootMotion(active.StartSeconds + active.DurationSeconds * .49f);
            var afterMidpoint = spec.SampleRootMotion(active.StartSeconds + active.DurationSeconds * .51f);
            if (root.TeleportsOrBlinks)
            {
                Assert.Equal(0, beforeMidpoint.Z);
                Assert.Equal(root.ForwardMeters, afterMidpoint.Z);
            }
            else
            {
                Assert.Equal(root.ForwardMeters * .5f, midpoint.Z, 4);
                if (root.ForwardMeters != 0 || root.VerticalMeters != 0 || root.LateralMeters != 0)
                    Assert.True(root.PeakVelocityMps > 0);
            }
        }

        [Fact]
        public void BlinkSkillsReachTheirDestinationBeforeAnyDamageCue()
        {
            var blinkSkills = SkillCatalog.All.Where(spec => spec.RootMotion.TeleportsOrBlinks).ToArray();
            Assert.Contains(blinkSkills, spec => spec.Id == "passo_da_alvorada");
            foreach (var spec in blinkSkills)
            {
                var active = spec.Phases[1];
                var blinkAt = active.StartSeconds + active.DurationSeconds * .5f;
                foreach (var cue in spec.Events.Where(cue => cue.Kind == TimelineEventKind.DamageBox))
                {
                    Assert.True(cue.TimeSeconds > blinkAt, spec.Id + " dispara dano antes de concluir o teleporte.");
                    var position = spec.SampleRootMotion(cue.TimeSeconds);
                    Assert.Equal(spec.RootMotion.ForwardMeters, position.Z);
                    Assert.Equal(spec.RootMotion.LateralMeters, position.X);
                }
            }
        }

        [Fact]
        public void InvulnerabilityIncludesBothEndsOfThePlaybackWindow()
        {
            var spec = SkillCatalog.GetById("absorver_carga");
            var cue = Assert.Single(spec.Events, e => e.Kind == TimelineEventKind.Invulnerability);
            var end = cue.TimeSeconds + cue.DurationSeconds;
            Assert.False(spec.IsInvulnerableAt(cue.TimeSeconds - .001f));
            Assert.True(spec.IsInvulnerableAt(cue.TimeSeconds));
            Assert.True(spec.IsInvulnerableAt(cue.TimeSeconds + cue.DurationSeconds / 2));
            Assert.True(spec.IsInvulnerableAt(end));
            Assert.False(spec.IsInvulnerableAt(end + .001f));
            Assert.False(spec.IsInvulnerableAt(float.NaN));
        }

        [Fact]
        public void SkillsWithoutAnInvulnerabilityCueDoNotGrantProtection()
        {
            var spec = SkillCatalog.GetById("lamina_de_indra");
            Assert.DoesNotContain(spec.Events, cue => cue.Kind == TimelineEventKind.Invulnerability);
            foreach (var cue in spec.Events) Assert.False(spec.IsInvulnerableAt(cue.TimeSeconds));
        }

        private static HumanoidPose Pose(float spinePitch) =>
            new HumanoidPose(0, 0, 0, spinePitch, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0);
    }
}
