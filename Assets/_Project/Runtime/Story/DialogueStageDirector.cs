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
        private sealed class StageLocation
        {
            public string Id;
            public GameObject Backdrop;
            public Transform LeftAnchor;
            public Transform RightAnchor;
        }

        [SerializeField] private FighterDataSO[] cast = Array.Empty<FighterDataSO>();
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
            ClearActors();
            if (nextLine >= chapter.Dialogue.Count)
            {
                chapter = null;
                ClearStage();
                narrationChanged.Invoke(false);
                subtitleChanged.Invoke(string.Empty);
                dialogueFinished.Invoke();
                return;
            }

            Current = chapter.Dialogue[nextLine++];
            if (!string.IsNullOrEmpty(Current.LocationId)) SetLocation(Current.LocationId);
            Place(Current.LeftSpeakers, stage?.LeftAnchor ?? leftAnchor, -1);
            Place(Current.RightSpeakers, stage?.RightAnchor ?? rightAnchor, 1);
            narrationChanged.Invoke(Current.IsNarration);
            subtitleChanged.Invoke(Current.Text);
        }

        private void SetLocation(string location)
        {
            stage = string.IsNullOrEmpty(location)
                ? null
                : Array.Find(locations, item => item != null && item.Id == location);
            foreach (var item in locations)
                if (item?.Backdrop != null) item.Backdrop.SetActive(item == stage);
        }

        private void Place(IReadOnlyList<string> ids, Transform anchor, int side)
        {
            if (anchor == null) return;
            for (var i = 0; i < ids.Count; i++)
            {
                var fighter = Array.Find(cast, item => item != null && item.FighterId == ids[i]);
                if (fighter == null || fighter.StagePrefab == null) continue;
                var actor = Instantiate(fighter.StagePrefab, anchor, false);
                actor.transform.localPosition = Vector3.right * (side * i * castSpacing);
                actor.transform.localRotation = Quaternion.identity;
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
