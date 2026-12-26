using System;
using System.Collections.Generic;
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

        private readonly List<GameObject> actors = new List<GameObject>();
        private CampaignChapter chapter;
        private StageLocation stage;
        private int nextLine;

        public DialogueNode Current { get; private set; }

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
            ClearStage();
            chapter = selection;
            nextLine = 0;
            if (chapter != null) Advance();
        }

        public void Advance()
        {
            if (chapter == null) return;
            if (nextLine >= chapter.Dialogue.Count)
            {
                chapter = null;
                EndStage();
                dialogueFinished.Invoke();
                return;
            }

            Present(chapter.Dialogue[nextLine++]);
        }

        public void Present(DialogueNode dialogue)
        {
            ClearActors();
            Current = dialogue;
            if (!string.IsNullOrEmpty(Current.LocationId)) SetLocation(Current.LocationId);
            Place(Current.LeftSpeakers, stage?.LeftAnchor ?? leftAnchor, -1);
            Place(Current.RightSpeakers, stage?.RightAnchor ?? rightAnchor, 1);
            narrationChanged.Invoke(Current.IsNarration);
            subtitleChanged.Invoke(Current.Text);
        }

        public void EndStage()
        {
            ClearStage();
            narrationChanged.Invoke(false);
            subtitleChanged.Invoke(string.Empty);
        }

        private void SetLocation(string location)
        {
            stage = string.IsNullOrEmpty(location)
                ? null
                : Array.Find(locations, item => item != null && item.Id == location);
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
                actors.Add(actor);
            }
        }

        private void ClearStage()
        {
            Current = null;
            ClearActors();
            SetLocation(null);
        }

        private void ClearActors()
        {
            foreach (var actor in actors)
            {
                if (actor == null) continue;
                actor.SetActive(false);
                Destroy(actor);
            }
            actors.Clear();
        }

        private void OnDisable()
        {
            chapter = null;
            ClearStage();
        }
    }
}
