using System;
using System.Linq;
using UnityEngine;
using VAT.Core.Story;

namespace VAT.Runtime.Data
{
    [CreateAssetMenu(menuName = "VAT/Chapter")]
    public sealed class ChapterDataSO : ScriptableObject
    {
        [Serializable]
        private sealed class DialogueEntry
        {
            public string[] LeftSpeakers;
            public string[] RightSpeakers;
            public string LocationId;
            [TextArea] public string Text;
            public bool IsNarration;

            public DialogueNode ToModel() =>
                new DialogueNode(LeftSpeakers, RightSpeakers, LocationId, Text ?? string.Empty, IsNarration);
        }

        [SerializeField] private string chapterId;
        [SerializeField] private string actId;
        [SerializeField] private string title;
        [SerializeField] private DialogueEntry[] dialogue = Array.Empty<DialogueEntry>();

        public string ChapterId => chapterId;
        public string ActId => actId;
        public string Title => title;

        public CampaignChapter ToModel() =>
            new CampaignChapter(chapterId, title, dialogue.Where(entry => entry != null).Select(entry => entry.ToModel()));
    }
}
