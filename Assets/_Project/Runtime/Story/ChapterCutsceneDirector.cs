using System;
using UnityEngine;
using UnityEngine.Events;
using UnityEngine.Playables;
using UnityEngine.Timeline;

namespace VAT.Runtime.Story
{
    public sealed class ChapterCutsceneDirector : MonoBehaviour
    {
        [Serializable]
        private sealed class TrackBinding
        {
            public TrackAsset Track;
            public UnityEngine.Object SceneObject;
        }

        [Serializable]
        private sealed class ChapterBinding
        {
            public string CutsceneId;
            public string ChapterId;
            public TimelineAsset Timeline;
            public TrackBinding[] Tracks = Array.Empty<TrackBinding>();
        }

        [SerializeField] private PlayableDirector director;
        [SerializeField] private ChapterBinding[] bindings = Array.Empty<ChapterBinding>();
        [SerializeField] private UnityEvent<string> cutsceneStarted = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> cutsceneFinished = new UnityEvent<string>();

        private string currentId;

        public UnityEvent<string> CutsceneStarted => cutsceneStarted;
        public UnityEvent<string> CutsceneFinished => cutsceneFinished;

        public void Play(string cutsceneId, string chapterId)
        {
            Cancel();
            if (string.IsNullOrEmpty(cutsceneId)) return;
            currentId = cutsceneId;
            var binding = Array.Find(bindings, item => item != null && item.ChapterId == chapterId &&
                (string.IsNullOrEmpty(item.CutsceneId) || item.CutsceneId == cutsceneId)) ??
                Array.Find(bindings, item => item != null && string.IsNullOrEmpty(item.ChapterId) &&
                    item.CutsceneId == cutsceneId);
            cutsceneStarted.Invoke(cutsceneId);
            if (currentId != cutsceneId) return;
            if (binding?.Timeline == null || director == null || !director.isActiveAndEnabled)
            {
                Finish();
                return;
            }

            foreach (var track in binding.Tracks)
                if (track?.Track != null) director.SetGenericBinding(track.Track, track.SceneObject);
            director.extrapolationMode = DirectorWrapMode.None;
            director.playableAsset = binding.Timeline;
            director.time = 0;
            director.stopped += OnStopped;
            director.Play();
        }

        public void Skip() => Finish();

        public void Cancel()
        {
            if (director != null)
            {
                director.stopped -= OnStopped;
                if (currentId != null && director.playableGraph.IsValid()) director.Stop();
            }
            currentId = null;
        }

        private void Finish()
        {
            var finishedId = currentId;
            Cancel();
            if (finishedId != null) cutsceneFinished.Invoke(finishedId);
        }

        private void OnStopped(PlayableDirector stopped)
        {
            if (stopped != director) return;
            director.stopped -= OnStopped;
            var finishedId = currentId;
            currentId = null;
            if (finishedId != null) cutsceneFinished.Invoke(finishedId);
        }

        private void OnDisable() => Cancel();
    }
}
