using System;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using UnityEngine;
using UnityEngine.Events;
using VAT.Core.Story;
using VAT.Runtime.Data;

namespace VAT.Runtime.Story
{
    public sealed class DialogueStageDirector : MonoBehaviour
    {
        [Serializable]
        public sealed class StageLocation
        {
            public string Id;
            public GameObject Backdrop;
            public Transform LeftAnchor;
            public Transform RightAnchor;
            public Transform CameraView;
            public CameraShot[] CameraShots = Array.Empty<CameraShot>();
        }

        [Serializable]
        public sealed class CameraShot
        {
            public string Cue;
            public Transform View;
        }

        [Serializable]
        public sealed class ActorTemplate
        {
            public string Id;
            public GameObject Visual;
        }

        [SerializeField] private FighterDataSO[] cast = Array.Empty<FighterDataSO>();
        [SerializeField] private ActorTemplate[] templates = Array.Empty<ActorTemplate>();
        [SerializeField] private GameObject fallbackVisual;
        [SerializeField] private StageLocation[] locations = Array.Empty<StageLocation>();
        [SerializeField] private Transform leftAnchor;
        [SerializeField] private Transform rightAnchor;
        [SerializeField, Min(0)] private float castSpacing = 1.1f;
        [SerializeField] private UnityEvent<string> subtitleChanged = new UnityEvent<string>();
        [SerializeField] private UnityEvent<bool> narrationChanged = new UnityEvent<bool>();
        [SerializeField] private UnityEvent dialogueFinished = new UnityEvent();
        [SerializeField] private UnityEvent<string> speakerChanged = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> cameraCueChanged = new UnityEvent<string>();
        [SerializeField] private Transform stageCamera;
        [SerializeField] private Behaviour[] explorationCameraDrivers = Array.Empty<Behaviour>();
        [SerializeField, Min(0)] private float cameraBlendSeconds = .4f;

        private readonly List<KeyValuePair<string, GameObject>> actors = new List<KeyValuePair<string, GameObject>>();
        private readonly List<Behaviour> pausedCameraDrivers = new List<Behaviour>();
        private IReadOnlyList<DialogueNode> lines;
        private StageLocation stage;
        private int nextLine;
        private bool inWorld;
        private bool holdLastFrame;
        private bool cameraOwned;
        private Vector3 explorationPosition;
        private Quaternion explorationRotation;
        private Coroutine cameraBlend;

        public DialogueNode Current { get; private set; }
        public string ActiveSpeakerId { get; private set; }
        public Transform ActiveSpeaker { get; private set; }
        public UnityEvent DialogueFinished => dialogueFinished;

        public void ConfigureStage(Transform left, Transform right, ActorTemplate[] actorTemplates,
            StageLocation[] stageLocations, GameObject npcPlaceholder)
        {
            leftAnchor = left;
            rightAnchor = right;
            templates = actorTemplates;
            locations = stageLocations;
            fallbackVisual = npcPlaceholder;
        }

        public void Play(ChapterDataSO data)
        {
            if (data != null) PlayChapter(data.ToModel());
        }

        public void PlayChapter(CampaignChapter selection)
        {
            PlayLines(selection?.Dialogue, false);
        }

        public void PlayLines(IReadOnlyList<DialogueNode> dialogue, bool seamlessInWorld, bool holdOnFinish = false)
        {
            ClearStage();
            inWorld = seamlessInWorld;
            holdLastFrame = holdOnFinish;
            lines = dialogue;
            nextLine = 0;
            if (lines != null) Advance();
        }

        public void Advance()
        {
            if (lines == null) return;
            if (nextLine >= lines.Count)
            {
                lines = null;
                if (!holdLastFrame) EndStage();
                dialogueFinished.Invoke();
                return;
            }

            Present(lines[nextLine++]);
        }

        public void Present(DialogueNode dialogue)
        {
            var location = inWorld ? dialogue.WorldAnchorId : dialogue.LocationId;
            if (Current == null || location != (inWorld ? Current.WorldAnchorId : Current.LocationId) ||
                !Current.LeftSpeakers.SequenceEqual(dialogue.LeftSpeakers) ||
                !Current.RightSpeakers.SequenceEqual(dialogue.RightSpeakers))
            {
                ClearActors();
                SetLocation(location);
                Place(dialogue.LeftSpeakers, stage?.LeftAnchor ?? (inWorld ? null : leftAnchor), -1);
                Place(dialogue.RightSpeakers, stage?.RightAnchor ?? (inWorld ? null : rightAnchor), 1);
            }
            Current = dialogue;
            ActiveSpeakerId = dialogue.IsNarration ? null : dialogue.ActiveSpeaker ??
                (dialogue.RightSpeakers.Count == 1 ? dialogue.RightSpeakers[0] :
                    dialogue.LeftSpeakers.Count == 1 ? dialogue.LeftSpeakers[0] : null);
            ActiveSpeaker = actors.Find(item => item.Key == ActiveSpeakerId).Value?.transform;
            FocusCamera(dialogue.CameraCue);
            narrationChanged.Invoke(Current.IsNarration);
            subtitleChanged.Invoke(Current.Text);
            speakerChanged.Invoke(ActiveSpeakerId ?? string.Empty);
            cameraCueChanged.Invoke(dialogue.CameraCue ?? string.Empty);
        }

        public void EndStage()
        {
            lines = null;
            ClearStage();
            narrationChanged.Invoke(false);
            subtitleChanged.Invoke(string.Empty);
            speakerChanged.Invoke(string.Empty);
            cameraCueChanged.Invoke(string.Empty);
        }

        private void SetLocation(string location)
        {
            stage = string.IsNullOrEmpty(location)
                ? null
                : Array.Find(locations, item => item != null && item.Id == location);
            if (!inWorld)
                foreach (var item in locations)
                    if (item?.Backdrop != null) item.Backdrop.SetActive(item.Backdrop == stage?.Backdrop);
        }

        private void Place(IReadOnlyList<string> ids, Transform anchor, int side)
        {
            if (anchor == null) return;
            for (var i = 0; i < ids.Count; i++)
            {
                var fighter = Array.Find(cast, item => item != null && item.FighterId == ids[i]);
                var visual = fighter?.StagePrefab
                    ?? Array.Find(templates, item => item != null && item.Id == ids[i])?.Visual ?? fallbackVisual;
                if (visual == null) continue;
                var actor = Instantiate(visual, anchor, false);
                actor.transform.localPosition = Vector3.right * (side * i * castSpacing);
                actor.transform.localRotation = fighter == null ? Quaternion.Euler(0, 180 + side * 30, 0) : Quaternion.identity;
                actor.SetActive(true);
                actors.Add(new KeyValuePair<string, GameObject>(ids[i], actor));
            }
        }

        private void ClearStage()
        {
            Current = null;
            ActiveSpeakerId = null;
            ActiveSpeaker = null;
            ClearActors();
            SetLocation(null);
            if (cameraOwned) MoveCamera(explorationPosition, explorationRotation, true);
        }

        private void ClearActors()
        {
            foreach (var item in actors)
            {
                var actor = item.Value;
                if (actor == null) continue;
                actor.SetActive(false);
                Destroy(actor);
            }
            actors.Clear();
        }

        private void OnDisable()
        {
            lines = null;
            ClearStage();
            if (cameraOwned)
            {
                if (cameraBlend != null) StopCoroutine(cameraBlend);
                if (stageCamera != null) stageCamera.SetPositionAndRotation(explorationPosition, explorationRotation);
                ReleaseCamera();
            }
        }

        private void FocusCamera(string cue)
        {
            if (!inWorld || stageCamera == null || stage == null) return;
            var shot = cue == null ? null : Array.Find(stage.CameraShots, item => item != null && item.Cue == cue)?.View;
            var view = shot != null ? shot : stage.CameraView;
            if (view == null) return;
            if (!cameraOwned)
            {
                cameraOwned = true;
                explorationPosition = stageCamera.position;
                explorationRotation = stageCamera.rotation;
                foreach (var driver in explorationCameraDrivers)
                {
                    if (driver == null || driver == this || !driver.enabled) continue;
                    pausedCameraDrivers.Add(driver);
                    driver.enabled = false;
                }
            }
            var rotation = view.rotation;
            if (shot == null && ActiveSpeaker != null)
            {
                var lookAt = ActiveSpeaker.position + Vector3.up * 1.3f - view.position;
                if (lookAt.sqrMagnitude > .001f) rotation = Quaternion.LookRotation(lookAt);
            }
            MoveCamera(view.position, rotation, false);
        }

        private void MoveCamera(Vector3 position, Quaternion rotation, bool release)
        {
            if (cameraBlend != null) StopCoroutine(cameraBlend);
            if (stageCamera != null && isActiveAndEnabled && cameraBlendSeconds > 0)
                cameraBlend = StartCoroutine(BlendCamera(position, rotation, release));
            else
            {
                if (stageCamera != null) stageCamera.SetPositionAndRotation(position, rotation);
                if (release) ReleaseCamera();
            }
        }

        private IEnumerator BlendCamera(Vector3 position, Quaternion rotation, bool release)
        {
            var startPosition = stageCamera.position;
            var startRotation = stageCamera.rotation;
            for (float elapsed = 0; elapsed < cameraBlendSeconds; elapsed += Time.unscaledDeltaTime)
            {
                var t = Mathf.SmoothStep(0, 1, elapsed / cameraBlendSeconds);
                stageCamera.SetPositionAndRotation(Vector3.Lerp(startPosition, position, t),
                    Quaternion.Slerp(startRotation, rotation, t));
                yield return null;
            }
            stageCamera.SetPositionAndRotation(position, rotation);
            cameraBlend = null;
            if (release) ReleaseCamera();
        }

        private void ReleaseCamera()
        {
            cameraOwned = false;
            foreach (var driver in pausedCameraDrivers)
                if (driver != null) driver.enabled = true;
            pausedCameraDrivers.Clear();
        }
    }
}
