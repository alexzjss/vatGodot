using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Animations;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Playables;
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
        private const string FbxFolder = Project + "/Art/Animations/Skills";
        private const string ControllerPath = FbxFolder + "/VAT_Skills.controller";
        private const int FrameRate = 60;

        [MenuItem("VAT/Skills/Generate Humanoid AnimationClips & Timelines")]
        public static void Generate() => Generate(preserveExistingTimelines: false);

        public static void GenerateMissing() => Generate(preserveExistingTimelines: true);

        private static void Generate(bool preserveExistingTimelines)
        {
            if (!AssetDatabase.IsValidFolder(OutputFolder))
                AssetDatabase.CreateFolder(Project, "GeneratedSkills");

            if (!AssetDatabase.IsValidFolder(FbxFolder))
                AssetDatabase.CreateFolder(Project + "/Art/Animations", "Skills");

            var referenceScene = default(Scene);
            try
            {
                var reference = new Dictionary<SkillCharacterId, (Vector3 Body, Quaternion Rotation, float Scale)>();
                var clips = new Dictionary<string, AnimationClip>();
                foreach (var spec in SkillCatalog.All)
                {
                    var clip = ImportClip(spec.Id);
                    if (clip == null)
                    {
                        var owner = spec.PrimaryCharacter == SkillCharacterId.Kaiser
                            ? SkillCharacterId.Shinkai : spec.PrimaryCharacter;
                        if (!reference.TryGetValue(owner, out var rig))
                        {
                            if (!referenceScene.IsValid()) referenceScene = EditorSceneManager.NewPreviewScene();
                            reference.Add(owner, rig = ReadRig(owner, referenceScene));
                        }
                        clip = GenerateClip(spec, rig);
                    }
                    clips.Add(spec.Id, clip);
                    GenerateTimeline(spec, clip, preserveExistingTimelines);
                }
                GenerateController(clips);
                AssetDatabase.SaveAssets();
                Debug.Log($"VAT: {SkillCatalog.All.Count} clips Humanoid e timelines gerados em {OutputFolder}.");
            }
            finally
            {
                if (referenceScene.IsValid()) EditorSceneManager.ClosePreviewScene(referenceScene);
            }
        }

        private static AnimationClip ImportClip(string id)
        {
            var path = $"{FbxFolder}/{id}.fbx";
            if (!File.Exists(path)) return null;
            if (AssetImporter.GetAtPath(path) is not ModelImporter importer)
                throw new InvalidOperationException("FBX não importado: " + path);
            if (importer.animationType != ModelImporterAnimationType.Human ||
                importer.avatarSetup != ModelImporterAvatarSetup.CreateFromThisModel || !importer.importAnimation)
            {
                importer.animationType = ModelImporterAnimationType.Human;
                importer.avatarSetup = ModelImporterAvatarSetup.CreateFromThisModel;
                importer.importAnimation = true;
                importer.SaveAndReimport();
            }
            var clip = AssetDatabase.LoadAllAssetsAtPath(path).OfType<AnimationClip>()
                .SingleOrDefault(asset => asset.humanMotion && !asset.name.StartsWith("__preview__", StringComparison.Ordinal));
            if (clip == null)
                throw new InvalidOperationException("FBX sem clipe Humanoid válido: " + path);
            return clip;
        }

        private static void GenerateController(Dictionary<string, AnimationClip> clips)
        {
            var controller = AssetDatabase.LoadAssetAtPath<AnimatorController>(ControllerPath);
            if (controller == null) controller = AnimatorController.CreateAnimatorControllerAtPath(ControllerPath);
            var machine = controller.layers[0].stateMachine;
            var idle = machine.states.Select(child => child.state).FirstOrDefault(state => state.name == "Idle");
            if (idle == null) idle = machine.AddState("Idle");
            machine.defaultState = idle;
            foreach (var entry in clips)
            {
                var state = machine.states.Select(child => child.state).FirstOrDefault(item => item.name == entry.Key);
                if (state == null) state = machine.AddState(entry.Key);
                state.motion = entry.Value;
                EditorUtility.SetDirty(state);
            }
            EditorUtility.SetDirty(machine);
            EditorUtility.SetDirty(controller);
        }

        public static void BindDirector(SkillAnimationDirector director)
        {
            var animator = director.GetComponentInChildren<Animator>(true);
            var controller = AssetDatabase.LoadAssetAtPath<AnimatorController>(ControllerPath);
            if (animator == null || controller == null)
                throw new InvalidOperationException("VAT: para vincular as habilidades, gere o controller e use um ator Humanoid.");
            var states = controller.layers[0].stateMachine.states.ToDictionary(child => child.state.name, child => child.state);
            var bindings = new List<SkillClipBinding>();
            foreach (var spec in SkillCatalog.All)
            {
                var timeline = AssetDatabase.LoadAssetAtPath<TimelineAsset>($"{OutputFolder}/{spec.Id}.playable");
                if (!states.TryGetValue(spec.Id, out var state) || state.motion is not AnimationClip clip || timeline == null)
                    throw new InvalidOperationException("Binding incompleto para a habilidade: " + spec.Id);
                bindings.Add(new SkillClipBinding(spec.Id, clip, timeline));
            }
            var player = director.GetComponent<PlayableDirector>();
            if (player == null) player = director.gameObject.AddComponent<PlayableDirector>();
            player.playOnAwake = false;
            animator.runtimeAnimatorController = controller;
            animator.applyRootMotion = false;
            director.ConfigureClips(animator, player, bindings);
            EditorUtility.SetDirty(player);
            EditorUtility.SetDirty(animator);
            EditorUtility.SetDirty(director);
            PrefabUtility.RecordPrefabInstancePropertyModifications(animator);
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

        private static void GenerateTimeline(SkillAnimationSpec spec, AnimationClip clip, bool preserveExisting)
        {
            var path = $"{OutputFolder}/{spec.Id}.playable";
            var timeline = AssetDatabase.LoadAssetAtPath<TimelineAsset>(path);
            if (timeline != null)
            {
                if (preserveExisting) return;
                var existing = timeline.GetOutputTracks().OfType<AnimationTrack>()
                    .FirstOrDefault(track => track.name == "Humanoid");
                if (existing != null)
                {
                    var clips = existing.GetClips().ToArray();
                    foreach (var timelineClip in clips)
                    {
                        if (timelineClip.asset is not AnimationPlayableAsset asset ||
                            asset.clip == null || asset.clip == clip) continue;
                        var animationPath = AssetDatabase.GetAssetPath(asset.clip);
                        if (animationPath != $"{OutputFolder}/{spec.Id}.anim" &&
                            animationPath != $"{FbxFolder}/{spec.Id}.fbx") continue;
                        asset.clip = clip;
                        EditorUtility.SetDirty(asset);
                    }
                    if (existing.infiniteClip != null || clips.Length > 0 || existing.GetChildTracks().Any()) return;
                }
                AddHumanoidClip(existing ?? timeline.CreateTrack<AnimationTrack>(null, "Humanoid"), spec, clip);
                EditorUtility.SetDirty(timeline);
                return;
            }

            timeline = ScriptableObject.CreateInstance<TimelineAsset>();
            AssetDatabase.CreateAsset(timeline, path);
            timeline.name = spec.DisplayName;
            timeline.durationMode = TimelineAsset.DurationMode.FixedLength;
            timeline.fixedDuration = spec.TotalDurationSeconds;
            AddHumanoidClip(timeline.CreateTrack<AnimationTrack>(null, "Humanoid"), spec, clip);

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

        private static void AddHumanoidClip(AnimationTrack animation, SkillAnimationSpec spec, AnimationClip clip)
        {
            var animationClip = animation.CreateClip(clip);
            animationClip.displayName = spec.DisplayName;
            animationClip.duration = spec.TotalDurationSeconds;
            animationClip.timeScale = clip.length / spec.TotalDurationSeconds;
            EditorUtility.SetDirty(animation);
        }

        private static void Mark(TrackAsset track, double time, string label, float intensity, float duration)
        {
            var marker = track.CreateMarker<SkillTimelineMarker>(time);
            marker.Configure(label, intensity, duration);
            EditorUtility.SetDirty(marker);
        }
    }
}
