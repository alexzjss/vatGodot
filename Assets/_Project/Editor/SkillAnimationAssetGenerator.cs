using System;
using System.Collections.Generic;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.Timeline;
using VAT.Core.Skills;
using VAT.Runtime.Skills;

namespace VAT.Editor
{
    public static class SkillAnimationAssetGenerator
    {
        private const string Project = "Assets/_Project";
        private const string OutputFolder = Project + "/GeneratedSkills";
        private const int FrameRate = 60;

        [MenuItem("VAT/Skills/Generate Humanoid AnimationClips & Timelines")]
        public static void Generate()
        {
            if (!AssetDatabase.IsValidFolder(OutputFolder))
                AssetDatabase.CreateFolder(Project, "GeneratedSkills");

            var referenceScene = EditorSceneManager.NewPreviewScene();
            try
            {
                var reference = new Dictionary<SkillCharacterId, (Vector3 Body, Quaternion Rotation, float Scale)>();
                foreach (var character in new[] { SkillCharacterId.Shinkai, SkillCharacterId.Thomas, SkillCharacterId.Mikhail })
                    reference.Add(character, ReadRig(character, referenceScene));
                reference.Add(SkillCharacterId.Kaiser, reference[SkillCharacterId.Shinkai]);

                foreach (var spec in SkillCatalog.All)
                {
                    var clip = GenerateClip(spec, reference[spec.PrimaryCharacter]);
                    GenerateTimeline(spec, clip);
                }
                AssetDatabase.SaveAssets();
                Debug.Log($"VAT: {SkillCatalog.All.Count} clips Humanoid e timelines gerados em {OutputFolder}.");
            }
            finally
            {
                EditorSceneManager.ClosePreviewScene(referenceScene);
            }
        }

        private static (Vector3, Quaternion, float) ReadRig(SkillCharacterId character, Scene scene)
        {
            var path = $"{Project}/Art/Models/{character}.fbx";
            var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(path);
            var instance = prefab == null ? null : PrefabUtility.InstantiatePrefab(prefab, scene) as GameObject;
            try
            {
                var animator = instance != null ? instance.GetComponentInChildren<Animator>() : null;
                if (animator == null || animator.avatar == null || !animator.avatar.isValid || !animator.isHuman)
                    throw new InvalidOperationException("FBX sem Avatar Humanoid válido: " + path);
                using (var handler = new HumanPoseHandler(animator.avatar, animator.transform))
                {
                    var pose = new HumanPose();
                    handler.GetHumanPose(ref pose);
                    var local = animator.transform.InverseTransformDirection(pose.bodyPosition - animator.transform.position / animator.humanScale);
                    return (local, Quaternion.Inverse(animator.transform.rotation) * pose.bodyRotation, animator.humanScale);
                }
            }
            finally
            {
                if (instance != null) UnityEngine.Object.DestroyImmediate(instance);
            }
        }

        private static AnimationClip GenerateClip(SkillAnimationSpec spec, (Vector3 Body, Quaternion Rotation, float Scale) rig)
        {
            var path = $"{OutputFolder}/{spec.Id}.anim";
            var clip = AssetDatabase.LoadAssetAtPath<AnimationClip>(path);
            if (clip == null)
            {
                clip = new AnimationClip();
                AssetDatabase.CreateAsset(clip, path);
            }

            clip.ClearCurves();
            clip.name = spec.DisplayName;
            clip.legacy = false;
            clip.frameRate = FrameRate;
            var keys = new Dictionary<string, List<Keyframe>>();
            var times = new SortedSet<float> { 0, spec.TotalDurationSeconds };
            foreach (var frame in spec.Keyframes.Keyframes) times.Add(frame.TimeNormalized * spec.TotalDurationSeconds);
            foreach (var cue in spec.Events) times.Add(cue.TimeSeconds);
            var active = spec.Phases[1];
            if (spec.RootMotion.TeleportsOrBlinks)
            {
                var blink = active.StartSeconds + active.DurationSeconds * .5f;
                times.Add(blink - .0001f);
                times.Add(blink + .0001f);
            }
            for (var i = 1; i < spec.TotalDurationSeconds * FrameRate; i++) times.Add(i / (float)FrameRate);

            foreach (var t in times)
            {
                var pose = spec.Keyframes.Sample(t / spec.TotalDurationSeconds);
                void Key(string property, float value)
                {
                    if (!keys.TryGetValue(property, out var list)) keys[property] = list = new List<Keyframe>();
                    list.Add(new Keyframe(t, value));
                }
                SkillHumanoidPose.ForEachMuscle(pose, (_, property, value) => Key(property, value));
                var root = spec.SampleRootMotion(t);
                var body = rig.Body + (SkillHumanoidPose.BodyOffset(pose) + new Vector3(root.X, root.Y, root.Z)) / rig.Scale;
                Key("RootT.x", body.x); Key("RootT.y", body.y); Key("RootT.z", body.z);
                Key("RootQ.x", rig.Rotation.x); Key("RootQ.y", rig.Rotation.y);
                Key("RootQ.z", rig.Rotation.z); Key("RootQ.w", rig.Rotation.w);
            }
            foreach (var entry in keys)
            {
                var curve = new AnimationCurve(entry.Value.ToArray());
                for (var i = 0; i < curve.length; i++)
                {
                    AnimationUtility.SetKeyLeftTangentMode(curve, i, AnimationUtility.TangentMode.Linear);
                    AnimationUtility.SetKeyRightTangentMode(curve, i, AnimationUtility.TangentMode.Linear);
                }
                AnimationUtility.SetEditorCurve(clip, EditorCurveBinding.FloatCurve("", typeof(Animator), entry.Key), curve);
            }
            clip.EnsureQuaternionContinuity();
            EditorUtility.SetDirty(clip);
            return clip;
        }

        private static void GenerateTimeline(SkillAnimationSpec spec, AnimationClip clip)
        {
            var path = $"{OutputFolder}/{spec.Id}.playable";
            var timeline = AssetDatabase.LoadAssetAtPath<TimelineAsset>(path);
            if (timeline == null)
            {
                timeline = ScriptableObject.CreateInstance<TimelineAsset>();
                AssetDatabase.CreateAsset(timeline, path);
            }
            var tracks = new List<TrackAsset>(timeline.GetRootTracks());
            AnimationTrack animation = null;
            foreach (var track in tracks)
            {
                if (animation == null && track is AnimationTrack humanoid && track.name == "Humanoid")
                    animation = humanoid;
                else
                    timeline.DeleteTrack(track);
            }

            timeline.name = spec.DisplayName;
            timeline.durationMode = TimelineAsset.DurationMode.FixedLength;
            timeline.fixedDuration = spec.TotalDurationSeconds;
            animation ??= timeline.CreateTrack<AnimationTrack>(null, "Humanoid");
            foreach (var existingClip in new List<TimelineClip>(animation.GetClips()))
                animation.DeleteClip(existingClip);
            var animationClip = animation.CreateClip(clip);
            animationClip.displayName = spec.DisplayName;
            animationClip.duration = spec.TotalDurationSeconds;

            var phases = timeline.CreateTrack<MarkerTrack>(null, "Fases / cancelamento");
            foreach (var phase in spec.Phases) Mark(phases, phase.StartSeconds, phase.PhaseType.ToString(), 0, phase.DurationSeconds);
            Mark(phases, spec.CancelWindow.StartSeconds, spec.CancelWindow.AllowsSkillCancel ? "Esquiva / habilidade" : "Esquiva", 0,
                spec.CancelWindow.EndSeconds - spec.CancelWindow.StartSeconds);

            var cues = new Dictionary<TimelineEventKind, MarkerTrack>();
            foreach (var cue in spec.Events)
            {
                if (!cues.TryGetValue(cue.Kind, out var track))
                    cues[cue.Kind] = track = timeline.CreateTrack<MarkerTrack>(null, cue.Kind.ToString());
                Mark(track, cue.TimeSeconds, cue.Tag, cue.Intensity, cue.DurationSeconds);
            }
            EditorUtility.SetDirty(timeline);
        }

        private static void Mark(TrackAsset track, double time, string label, float intensity, float duration)
        {
            var marker = track.CreateMarker<SkillTimelineMarker>(time);
            marker.Configure(label, intensity, duration);
            EditorUtility.SetDirty(marker);
        }
    }
}
