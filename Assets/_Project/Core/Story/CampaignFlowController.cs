using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.Serialization;

namespace VAT.Core.Story
{
    public sealed class CampaignFlowController
    {
        private readonly CampaignModel campaign;
        private int chapterIndex;

        public CampaignFlowController(CampaignModel campaign, StorySaveState save = null)
        {
            this.campaign = campaign ?? throw new ArgumentNullException(nameof(campaign));
            if (save == null)
            {
                Save = new StorySaveState();
                EnterChapter();
            }
            else
            {
                Save = StorySaveState.FromJson(save.ToJson());
                chapterIndex = Save.CompletedChapters.Count;
                ValidateProgress();
            }
        }

        public StorySaveState Save { get; }
        public CampaignChapter CurrentChapter => chapterIndex < campaign.Chapters.Count ? campaign.Chapters[chapterIndex] : null;
        public StoryFlowPhase CurrentPhase => Save.CurrentPhase;
        public ChapterTransition IncomingTransition => CurrentChapter?.Transitions.FirstOrDefault(item => item.To == CurrentPhase);
        public string CurrentWorldAnchorId => IncomingTransition?.WorldAnchorId ?? CurrentChapter?.EntryLocationId;
        public bool RequiresWorldArrival => (IncomingTransition?.RequiresArrival ?? false) ||
            (CurrentPhase == StoryFlowPhase.Cutscene && (CurrentChapter?.EntryRequiresArrival ?? false));
        public ChapterObjective ActiveObjective => CurrentChapter?.Objectives.FirstOrDefault(objective =>
            objective.Phase == CurrentPhase && !Save.IsObjectiveComplete(CurrentChapter.Id, objective.Id));
        public IEnumerable<StoryDecision> ActiveDecisions => CurrentChapter?.Decisions.Where(decision =>
            decision.Phase == CurrentPhase && !Save.Decisions.ContainsKey(decision.Id)) ?? Enumerable.Empty<StoryDecision>();

        public bool TryFinishCutscene() => CurrentPhase == StoryFlowPhase.Cutscene && Advance();

        public bool TryFinishDialogue()
        {
            if (CurrentPhase != StoryFlowPhase.Dialogue && CurrentPhase != StoryFlowPhase.PostBattle) return false;
            if (ActiveDecisions.Any()) return false;
            CompletePhaseObjectives();
            return Advance();
        }

        public bool CanInteract(string targetId, string worldAnchorId)
        {
            var objective = ActiveObjective;
            return CurrentPhase == StoryFlowPhase.Exploration && objective != null && objective.TargetId == targetId &&
                (objective.WorldAnchorId == null || objective.WorldAnchorId == worldAnchorId);
        }

        public bool TryInteract(string targetId, string worldAnchorId)
        {
            if (!CanInteract(targetId, worldAnchorId)) return false;
            Save.CompleteObjective(CurrentChapter.Id, ActiveObjective.Id);
            return true;
        }

        public bool TryFinishExploration() =>
            CurrentPhase == StoryFlowPhase.Exploration && ActiveObjective == null && Advance();

        public bool TryResolveBattle(bool victory)
        {
            if (CurrentPhase != StoryFlowPhase.Battle || !victory) return false;
            CompletePhaseObjectives();
            return Advance();
        }

        public bool TryRecordDecision(string decisionId, string optionId)
        {
            var option = ActiveDecisions.FirstOrDefault(decision => decision.Id == decisionId)?.Options
                .FirstOrDefault(item => item.Id == optionId);
            if (option == null) return false;
            Save.RecordDecision(decisionId, option);
            return true;
        }

        private void EnterChapter()
        {
            Save.CurrentChapterId = CurrentChapter?.Id;
            Save.CurrentPhase = CurrentChapter?.EntryPhase ?? StoryFlowPhase.Complete;
        }

        private void CompletePhaseObjectives()
        {
            foreach (var objective in CurrentChapter.Objectives.Where(objective => objective.Phase == CurrentPhase))
                Save.CompleteObjective(CurrentChapter.Id, objective.Id);
        }

        private bool Advance()
        {
            var chapter = CurrentChapter;
            var next = chapter.Transitions.Count == 0 ? StoryFlowPhase.Complete :
                chapter.Transitions.Single(item => item.From == CurrentPhase).To;
            if (next == StoryFlowPhase.Complete)
            {
                Save.CompleteChapter(chapter.Id);
                chapterIndex++;
                EnterChapter();
            }
            else Save.CurrentPhase = next;
            return true;
        }

        private void ValidateProgress()
        {
            if (chapterIndex > campaign.Chapters.Count ||
                !Save.CompletedChapters.SequenceEqual(campaign.Chapters.Take(chapterIndex).Select(chapter => chapter.Id)) ||
                Save.CurrentChapterId != CurrentChapter?.Id ||
                (CurrentChapter == null ? Save.CurrentPhase != StoryFlowPhase.Complete :
                    PhaseIndex(CurrentChapter, Save.CurrentPhase) < 0))
                throw new SerializationException("The story save does not match the campaign path.");

            var flags = new HashSet<string>(StringComparer.Ordinal);
            var objectives = new HashSet<string>(StringComparer.Ordinal);
            var decisions = new HashSet<string>(StringComparer.Ordinal);
            for (var i = 0; i < campaign.Chapters.Count && i <= chapterIndex; i++)
            {
                var chapter = campaign.Chapters[i];
                var reached = i < chapterIndex ? int.MaxValue : PhaseIndex(chapter, Save.CurrentPhase);
                var missedObjective = false;
                foreach (var objective in chapter.Objectives)
                {
                    var phase = PhaseIndex(chapter, objective.Phase);
                    var complete = Save.IsObjectiveComplete(chapter.Id, objective.Id);
                    if ((phase < reached && !complete) || (complete && (phase > reached ||
                        (phase == reached && (Save.CurrentPhase != StoryFlowPhase.Exploration || missedObjective)))))
                        throw new SerializationException("Invalid quest progress in story save.");
                    if (complete) objectives.Add(StorySaveState.ObjectiveKey(chapter.Id, objective.Id));
                    if (phase == reached && !complete) missedObjective = true;
                }
                foreach (var decision in chapter.Decisions)
                {
                    var phase = PhaseIndex(chapter, decision.Phase);
                    if (!Save.Decisions.TryGetValue(decision.Id, out var optionId))
                    {
                        if (phase < reached) throw new SerializationException("Missing decision in story save.");
                        continue;
                    }
                    var option = decision.Options.FirstOrDefault(item => item.Id == optionId);
                    if (option == null || phase > reached)
                        throw new SerializationException("Invalid decision in story save.");
                    decisions.Add(decision.Id);
                    flags.Add(option.Flag);
                }
            }
            if (!objectives.SetEquals(Save.CompletedObjectives) || !decisions.SetEquals(Save.Decisions.Keys) ||
                !flags.SetEquals(Save.Flags))
                throw new SerializationException("Unknown objectives, decisions or flags in story save.");
        }

        private static int PhaseIndex(CampaignChapter chapter, StoryFlowPhase phase)
        {
            if (chapter.Transitions.Count == 0) return phase == StoryFlowPhase.Dialogue ? 0 : -1;
            for (var i = 0; i < chapter.Transitions.Count; i++)
                if (chapter.Transitions[i].From == phase) return i;
            return -1;
        }
    }
}
