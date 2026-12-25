using System;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.UI;

namespace VAT.Runtime.UI
{
    public sealed class MenuPreviewStage : MonoBehaviour
    {
        [Serializable]
        public sealed class Actor
        {
            public string Id;
            public GameObject Model;
        }

        [SerializeField] private Camera previewCamera;
        [SerializeField] private Actor[] actors = Array.Empty<Actor>();
        [SerializeField] private Light key;
        [SerializeField] private Light rim;
        [SerializeField] private Shader celShader;
        private readonly Dictionary<Material, Material> celMaterials = new Dictionary<Material, Material>();
        private RenderTexture frame;
        private Light previousSun;
        private Actor current;
        private bool back;
        private bool reducedMotion;
        private float gestureAt = -10;
        private SheetPose pose;
        private string itemId;
        private Transform shownProp;
        [SerializeField] private Actor[] props = Array.Empty<Actor>();

        public Texture Frame => frame;

        public void Configure(Camera camera, Actor[] models, Actor[] weapons, Light keyLight, Light rimLight, Shader shader)
        {
            previewCamera = camera;
            actors = models;
            props = weapons;
            key = keyLight;
            rim = rimLight;
            celShader = shader;
        }

        private void Awake()
        {
            if (celShader == null) return;
            foreach (var actor in actors)
            foreach (var renderer in actor.Model.GetComponentsInChildren<Renderer>(true))
            {
                var slots = renderer.sharedMaterials;
                for (int i = 0; i < slots.Length; i++)
                {
                    var source = slots[i];
                    if (source == null || source.shader == celShader) continue;
                    if (!celMaterials.TryGetValue(source, out var material))
                    {
                        var color = source.HasProperty("_BaseColor") ? source.GetColor("_BaseColor") :
                            source.HasProperty("_Color") ? source.GetColor("_Color") : Color.gray;
                        var map = source.mainTexture;
                        material = new Material(celShader);
                        material.SetColor("_BaseColor", color);
                        if (map != null) material.SetTexture("_BaseMap", map);
                        celMaterials.Add(source, material);
                    }
                    slots[i] = material;
                }
                renderer.sharedMaterials = slots;
            }
        }

        internal bool Show(string id, SheetPose nextPose, bool fromBehind, bool motionReduced, string previewItem = null)
        {
            if (previewCamera == null) return false;
            var match = Array.Find(actors, actor => actor.Id == id && actor.Model != null);
            if (match == null)
            {
                Hide();
                return false;
            }
            if (frame == null)
            {
                frame = new RenderTexture(600, 800, 24, RenderTextureFormat.ARGB32) { name = "VAT • Antevisão do herói" };
                frame.Create();
                previewCamera.targetTexture = frame;
            }
            if (current != match)
            {
                if (current != null) current.Model.SetActive(false);
                current = match;
                current.Model.SetActive(true);
                gestureAt = Time.unscaledTime;
            }
            if (pose != nextPose || itemId != previewItem) gestureAt = Time.unscaledTime;
            itemId = previewItem;
            pose = nextPose;
            back = fromBehind;
            reducedMotion = motionReduced;
            if (shownProp != null) shownProp.gameObject.SetActive(false);
            var prop = pose == SheetPose.ShowWeapon ? Array.Find(props, actor => actor.Id == previewItem && actor.Model != null) : null;
            shownProp = prop?.Model.transform;
            if (shownProp != null) shownProp.gameObject.SetActive(true);
            previewCamera.enabled = true;
            if (key != null && !key.enabled)
            {
                previousSun = RenderSettings.sun;
                key.enabled = true;
                RenderSettings.sun = key;
            }
            if (rim != null) rim.enabled = true;
            return true;
        }

        internal void Gesture(string id)
        {
            if (current?.Id != id) return;
            gestureAt = Time.unscaledTime;
            foreach (var animator in current.Model.GetComponentsInChildren<Animator>())
            {
                if (animator.runtimeAnimatorController == null) continue;
                if (Array.Exists(animator.parameters, parameter => parameter.name == "Pick" && parameter.type == AnimatorControllerParameterType.Trigger))
                    animator.SetTrigger("Pick");
            }
        }

        internal void Hide()
        {
            if (current != null) current.Model.SetActive(false);
            if (shownProp != null) shownProp.gameObject.SetActive(false);
            current = null;
            if (previewCamera != null) previewCamera.enabled = false;
            if (key != null && key.enabled)
            {
                if (RenderSettings.sun == key) RenderSettings.sun = previousSun;
                key.enabled = false;
            }
            if (rim != null) rim.enabled = false;
        }

        private void LateUpdate()
        {
            if (current == null) return;
            float elapsed = Time.unscaledTime - gestureAt;
            float gesture = reducedMotion || elapsed > .72f ? 0 : Mathf.Sin(elapsed / .72f * Mathf.PI) * 15;
            float idle = reducedMotion ? 0 : 2 * Mathf.Sin(Time.unscaledTime * .7f);
            float angle = back ? 0 : pose switch
            {
                SheetPose.ShowWeapon => 151,
                SheetPose.Cast => 206,
                SheetPose.Inspect => 163,
                SheetPose.Turn => 229,
                _ => 180
            };
            current.Model.transform.localRotation = Quaternion.Euler(0, angle + idle + gesture, 0);
            if (shownProp != null) shownProp.localRotation = Quaternion.Euler(0, -8, -32 + gesture);
        }

        private void OnDestroy()
        {
            Hide();
            foreach (var material in celMaterials.Values) Destroy(material);
            if (frame == null) return;
            if (previewCamera != null) previewCamera.targetTexture = null;
            frame.Release();
            Destroy(frame);
        }
    }
}
