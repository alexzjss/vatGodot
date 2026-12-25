using System;
using System.Linq;
using UnityEngine;
using UnityEngine.InputSystem;
using VAT.Core.Story;
using VAT.Runtime.Story;

namespace VAT.Runtime.World
{
    public sealed class WorldStoryInteraction : MonoBehaviour
    {
        [SerializeField] private OpenWorldPlayerController player;
        [SerializeField] private DialogueStageDirector director;
        [SerializeField] private TextAsset campaign;
        [SerializeField] private Transform sceneOrigin;
        private CampaignModel chapters;

        public void Configure(OpenWorldPlayerController explorer, DialogueStageDirector stage, TextAsset seed, Transform origin)
        {
            player = explorer; director = stage; campaign = seed; sceneOrigin = origin;
        }

        private void OnEnable()
        {
            if (player) player.ChapterRequested += Present;
        }

        private void OnDisable()
        {
            if (player) player.ChapterRequested -= Present;
        }

        private void Present(string id)
        {
            if (!director || !campaign || !sceneOrigin) return;
            if (chapters == null) chapters = LoreSeedLoader.LoadCampaignJson(campaign.text);
            var chapter = chapters.Chapters.FirstOrDefault(item => string.Equals(item.Id, id, StringComparison.Ordinal));
            if (chapter == null || chapter.Dialogue.Count == 0) return;
            sceneOrigin.SetPositionAndRotation(player.transform.position + Vector3.forward * 3, Quaternion.identity);
            director.PlayChapter(chapter);
        }

        private void Update()
        {
            if (director && director.Current != null && Keyboard.current != null && Keyboard.current.enterKey.wasPressedThisFrame)
                director.Advance();
        }

        private void OnGUI()
        {
            if (!director || director.Current == null) return;
            var line = director.Current;
            var speakers = string.Join(" • ", line.LeftSpeakers.Concat(line.RightSpeakers));
            GUILayout.BeginArea(new Rect(Screen.width * .14f, Screen.height - 154, Screen.width * .72f, 112), GUI.skin.box);
            if (!line.IsNarration && speakers.Length > 0) GUILayout.Label(speakers.ToUpperInvariant());
            GUILayout.Label(line.Text);
            GUILayout.Label("Enter  •  Continuar");
            GUILayout.EndArea();
        }
    }
}
