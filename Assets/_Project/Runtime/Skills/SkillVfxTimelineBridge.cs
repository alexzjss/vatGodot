using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Events;
using VAT.Core.Skills;

namespace VAT.Runtime.Skills
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(SkillAnimationDirector))]
    public sealed class SkillVfxTimelineBridge : MonoBehaviour
    {
        [Serializable]
        private sealed class Effect
        {
            public string tag;
            public ParticleSystem particles;
            public AudioClip audioClip;
            public TrailRenderer trail;
        }

        [Serializable] private sealed class CueEvent : UnityEvent<string, float, float> { }
        [Serializable] private sealed class DarkenEvent : UnityEvent<float> { }

        private sealed class ArenaLightCut
        {
            public ArenaLightCut(float baseIntensity) => BaseIntensity = baseIntensity;

            public float BaseIntensity { get; }
            public Dictionary<SkillVfxTimelineBridge, float> Cuts { get; } = new();

            public void Apply(Light light)
            {
                if (light == null) return;
                var darken = 0f;
                foreach (var amount in Cuts.Values) darken = Mathf.Max(darken, amount);
                light.intensity = BaseIntensity * (1 - darken);
            }
        }

        private static readonly Dictionary<Light, ArenaLightCut> ArenaLightCuts = new();

        [SerializeField] private Effect[] effects = Array.Empty<Effect>();
        [SerializeField] private AudioSource audioSource;
        [SerializeField] private Camera cinematicCamera;
        [SerializeField] private Vector3 closeUpOffset = new Vector3(1.4f, 1.6f, 2.5f);
        [SerializeField] private Vector3 lookAtOffset = new Vector3(0, 1.35f, 0);
        [SerializeField] private Light[] arenaLights = Array.Empty<Light>();
        [SerializeField] private CueEvent vfx = new CueEvent();
        [SerializeField] private CueEvent sfx = new CueEvent();
        [SerializeField] private CueEvent hitStop = new CueEvent();
        [SerializeField] private DarkenEvent arenaDarken = new DarkenEvent();

        private SkillAnimationDirector director;
        private bool cutting;
        private bool hasCloseUp;
        private bool wasCameraEnabled;
        private float savedFov;
        private Vector3 savedPosition;
        private Quaternion savedRotation;
        private readonly HashSet<Light> activeLights = new();
        private float[] trailEnds;

        public void ConfigureCinematic(Camera closeUp, Light arenaLight)
        {
            cinematicCamera = closeUp;
            arenaLights = arenaLight == null ? Array.Empty<Light>() : new[] { arenaLight };
        }

        private void OnEnable()
        {
            director = GetComponent<SkillAnimationDirector>();
            director.EventTriggered += Dispatch;
            director.CinematicEnded += RestoreCinematic;
            director.PlaybackEnded += ClearEffects;
            trailEnds = new float[effects.Length];
        }

        private void LateUpdate()
        {
            if (hasCloseUp && cinematicCamera != null)
            {
                cinematicCamera.transform.position = transform.TransformPoint(closeUpOffset);
                cinematicCamera.transform.LookAt(transform.TransformPoint(lookAtOffset));
            }
            for (var i = 0; i < effects.Length; i++)
                if (trailEnds[i] > 0 && director.ElapsedSeconds >= trailEnds[i])
                    StopTrail(i);
        }

        private void Dispatch(SkillAnimationSpec spec, SkillTimelineEvent cue)
        {
            switch (cue.Kind)
            {
                case TimelineEventKind.Vfx:
                    for (var i = 0; i < effects.Length; i++)
                    {
                        var effect = effects[i];
                        if (effect == null || effect.tag != cue.Tag) continue;
                        if (effect.particles != null) effect.particles.Play(true);
                        if (effect.trail == null) continue;
                        effect.trail.Clear();
                        effect.trail.emitting = true;
                        trailEnds[i] = cue.TimeSeconds + cue.DurationSeconds;
                    }
                    vfx.Invoke(cue.Tag, cue.Intensity, cue.DurationSeconds);
                    break;
                case TimelineEventKind.Sfx:
                    foreach (var effect in effects)
                        if (effect != null && effect.tag == cue.Tag && effect.audioClip != null && audioSource != null)
                            audioSource.PlayOneShot(effect.audioClip, cue.Intensity);
                    sfx.Invoke(cue.Tag, cue.Intensity, cue.DurationSeconds);
                    break;
                case TimelineEventKind.HitStop:
                    hitStop.Invoke(cue.Tag, cue.Intensity, cue.DurationSeconds);
                    break;
                case TimelineEventKind.CameraCut:
                    Cut(spec.Camera);
                    break;
            }
        }

        private void Cut(CinematicCameraSpec camera)
        {
            if (cutting) RestoreCinematic();
            cutting = true;
            hasCloseUp = cinematicCamera != null && camera.Style == CameraCutStyle.DramaticCloseUp;
            if (hasCloseUp)
            {
                wasCameraEnabled = cinematicCamera.enabled;
                savedFov = cinematicCamera.fieldOfView;
                savedPosition = cinematicCamera.transform.position;
                savedRotation = cinematicCamera.transform.rotation;
                cinematicCamera.fieldOfView = camera.FovOverride;
                cinematicCamera.enabled = true;
            }

            foreach (var light in arenaLights)
            {
                if (light == null || !activeLights.Add(light)) continue;
                if (!ArenaLightCuts.TryGetValue(light, out var state))
                    ArenaLightCuts[light] = state = new ArenaLightCut(light.intensity);
                state.Cuts.Add(this, camera.ArenaDarkenAlpha);
                state.Apply(light);
            }
            arenaDarken.Invoke(camera.ArenaDarkenAlpha);
        }

        private void RestoreCinematic()
        {
            if (!cutting) return;
            cutting = false;
            if (hasCloseUp && cinematicCamera != null)
            {
                cinematicCamera.enabled = wasCameraEnabled;
                cinematicCamera.fieldOfView = savedFov;
                cinematicCamera.transform.SetPositionAndRotation(savedPosition, savedRotation);
            }
            hasCloseUp = false;
            foreach (var light in activeLights)
            {
                var state = ArenaLightCuts[light];
                state.Cuts.Remove(this);
                state.Apply(light);
                if (state.Cuts.Count == 0) ArenaLightCuts.Remove(light);
            }
            activeLights.Clear();
            arenaDarken.Invoke(0);
        }

        private void StopTrail(int index)
        {
            trailEnds[index] = 0;
            var trail = effects[index]?.trail;
            if (trail != null) trail.emitting = false;
        }

        private void ClearEffects(SkillAnimationSpec _, bool cancelled)
        {
            for (var i = 0; i < effects.Length; i++)
            {
                StopTrail(i);
                if (cancelled && effects[i]?.particles != null)
                    effects[i].particles.Stop(true, ParticleSystemStopBehavior.StopEmitting);
            }
        }

        private void OnDisable()
        {
            director.EventTriggered -= Dispatch;
            director.CinematicEnded -= RestoreCinematic;
            director.PlaybackEnded -= ClearEffects;
            RestoreCinematic();
            ClearEffects(null, true);
        }
    }
}
