using System;
using System.IO;
using System.Linq;
using System.Runtime.Serialization;
using UnityEngine;
using UnityEngine.Events;
using VAT.Core.Story;

namespace VAT.Runtime.Story
{
    [DisallowMultipleComponent]
    public sealed class CampaignRuntimeController : MonoBehaviour
    {
        [SerializeField] private TextAsset campaignSeed;
        [SerializeField] private DialogueStageDirector dialogue;
        [SerializeField] private ChapterCutsceneDirector cutscenes;
        [SerializeField] private UnityEvent<string> chapterChanged = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> phaseChanged = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> worldAnchorChanged = new UnityEvent<string>();
        [SerializeField] private UnityEvent<bool> playerControlChanged = new UnityEvent<bool>();
        [SerializeField] private UnityEvent<string> explorationStarted = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> battleRequested = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> battleDefeated = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> objectiveChanged = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> objectiveCompleted = new UnityEvent<string>();
        [SerializeField] private UnityEvent<string> decisionRequested = new UnityEvent<string>();
        [SerializeField] private UnityEvent campaignCompleted = new UnityEvent();
        [SerializeField] private UnityEvent<string> campaignError = new UnityEvent<string>();

        private CampaignFlowController flow;
        private string announcedChapter;
        private bool waitingForArrival;
        private bool presentingDialogue;
        private bool awaitingDecision;
        private bool battleActive;
        private bool started;
        private int phaseRevision;

        public CampaignChapter CurrentChapter => flow?.CurrentChapter;
        public StoryFlowPhase CurrentPhase => flow?.CurrentPhase ?? StoryFlowPhase.Complete;
        public string CurrentWorldAnchorId => flow?.CurrentWorldAnchorId;
        public ChapterObjective ActiveObjective => flow?.ActiveObjective;
        public StoryDecision PendingDecision => awaitingDecision ? flow?.ActiveDecisions.FirstOrDefault() : null;
        public StorySaveState SaveState => flow?.Save;
        public bool WaitingForArrival => waitingForArrival;
        private static string SavePath => Path.Combine(Application.persistentDataPath, "campaign-story.json");

        private void OnEnable()
        {
            if (dialogue != null) dialogue.DialogueFinished.AddListener(OnDialogueFinished);
            if (cutscenes != null) cutscenes.CutsceneFinished.AddListener(OnCutsceneFinished);
            if (started && flow != null) DispatchPhase();
        }

        private void Start()
        {
            started = true;
            OpenCampaign(false);
        }

        public void StartNewCampaign() => OpenCampaign(true);

        public void AdvanceDialogue()
        {
            if (presentingDialogue) dialogue.Advance();
        }

        public void SkipEntryCutscene()
        {
            if (CurrentPhase == StoryFlowPhase.Cutscene && cutscenes != null) cutscenes.Skip();
        }

        public bool CanInteract(string targetId, string worldAnchorId) =>
            isActiveAndEnabled && (flow?.CanInteract(targetId, worldAnchorId) ?? false);

        public bool TryInteract(string targetId, string worldAnchorId)
        {
            var objective = ActiveObjective;
            if (!CanInteract(targetId, worldAnchorId) || !flow.TryInteract(targetId, worldAnchorId)) return false;
            var advanced = flow.TryFinishExploration();
            Persist();
            objectiveCompleted.Invoke(objective.Id);
            if (advanced) DispatchPhase();
            else PublishObjective();
            return true;
        }

        public bool TryArrive(string worldAnchorId)
        {
            if (!isActiveAndEnabled || !waitingForArrival || worldAnchorId != CurrentWorldAnchorId) return false;
            waitingForArrival = false;
            RunPhase();
            return true;
        }

        public void ReportBattleResult(bool victory)
        {
            if (!battleActive || CurrentPhase != StoryFlowPhase.Battle) return;
            battleActive = false;
            if (!victory)
            {
                battleDefeated.Invoke(CurrentChapter.BattleId);
                return;
            }
            var completed = PhaseObjectives();
            if (flow.TryResolveBattle(true)) CommitProgress(completed);
        }

        public void RetryBattle()
        {
            if (CurrentPhase == StoryFlowPhase.Battle && !waitingForArrival && !battleActive) RunPhase();
        }

        public bool Choose(string decisionId, string optionId)
        {
            if (PendingDecision?.Id != decisionId || !flow.TryRecordDecision(decisionId, optionId)) return false;
            PublishDecisionOrAdvance();
            return true;
        }

        private void OpenCampaign(bool newGame)
        {
            if (!isActiveAndEnabled) return;
            try
            {
                if (campaignSeed == null || dialogue == null || !dialogue.isActiveAndEnabled)
                    throw new InvalidOperationException("Configure o seed e um palco de diálogo ativo para a campanha.");
                var campaign = LoreSeedLoader.LoadCampaignJson(campaignSeed.text);
                var save = !newGame && File.Exists(SavePath) ? StorySaveState.FromJson(File.ReadAllText(SavePath)) : null;
                var loaded = new CampaignFlowController(campaign, save);
                if (cutscenes != null) cutscenes.Cancel();
                dialogue.EndStage();
                announcedChapter = null;
                flow = loaded;
                Persist();
                DispatchPhase();
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException ||
                ex is SerializationException || ex is ArgumentException || ex is InvalidOperationException)
            {
                ReportError("Não foi possível abrir a campanha: " + ex.Message);
            }
        }

        private void DispatchPhase()
        {
            var revision = ++phaseRevision;
            var needsArrival = flow.RequiresWorldArrival;
            waitingForArrival = needsArrival;
            presentingDialogue = false;
            awaitingDecision = false;
            battleActive = false;
            var chapterId = CurrentChapter?.Id;
            if (chapterId != announcedChapter)
            {
                announcedChapter = chapterId;
                chapterChanged.Invoke(chapterId ?? string.Empty);
            }
            phaseChanged.Invoke(CurrentPhase.ToString());
            PublishObjective();
            if (revision != phaseRevision || !isActiveAndEnabled) return;
            if (needsArrival)
            {
                if (waitingForArrival) playerControlChanged.Invoke(true);
            }
            else RunPhase();
        }

        private void RunPhase()
        {
            var revision = phaseRevision;
            playerControlChanged.Invoke(CurrentPhase == StoryFlowPhase.Exploration ||
                CurrentPhase == StoryFlowPhase.Battle || CurrentPhase == StoryFlowPhase.Complete);
            if (revision != phaseRevision || !isActiveAndEnabled) return;
            switch (CurrentPhase)
            {
                case StoryFlowPhase.Cutscene:
                    if (cutscenes != null && cutscenes.isActiveAndEnabled)
                        cutscenes.Play(CurrentChapter.EntryCutsceneId, CurrentChapter.Id);
                    else OnCutsceneFinished(CurrentChapter.EntryCutsceneId);
                    break;
                case StoryFlowPhase.Dialogue:
                case StoryFlowPhase.PostBattle:
                    presentingDialogue = true;
                    dialogue.PlayLines(CurrentChapter.Dialogue.Where(line => line.Phase == CurrentPhase).ToArray(),
                        flow.IncomingTransition?.SeamlessInWorld ?? false, true);
                    break;
                case StoryFlowPhase.Exploration:
                    if (flow.TryFinishExploration()) CommitProgress(Array.Empty<string>());
                    else explorationStarted.Invoke(CurrentWorldAnchorId);
                    break;
                case StoryFlowPhase.Battle:
                    battleActive = true;
                    battleRequested.Invoke(CurrentChapter.BattleId);
                    break;
                case StoryFlowPhase.Complete:
                    campaignCompleted.Invoke();
                    break;
            }
        }

        private void OnCutsceneFinished(string id)
        {
            if (CurrentPhase == StoryFlowPhase.Cutscene && id == CurrentChapter.EntryCutsceneId && flow.TryFinishCutscene())
                CommitProgress(Array.Empty<string>());
        }

        private void OnDialogueFinished()
        {
            if (!presentingDialogue) return;
            presentingDialogue = false;
            awaitingDecision = true;
            PublishDecisionOrAdvance();
        }

        private void PublishDecisionOrAdvance()
        {
            if (PendingDecision != null)
            {
                Persist();
                decisionRequested.Invoke(PendingDecision.Id);
                return;
            }
            var completed = PhaseObjectives();
            if (flow.TryFinishDialogue())
            {
                awaitingDecision = false;
                dialogue.EndStage();
                CommitProgress(completed);
            }
        }

        private string[] PhaseObjectives() => CurrentChapter?.Objectives.Where(objective => objective.Phase == CurrentPhase &&
            !flow.Save.IsObjectiveComplete(CurrentChapter.Id, objective.Id)).Select(objective => objective.Id).ToArray() ??
            Array.Empty<string>();

        private void CommitProgress(string[] completedObjectives)
        {
            Persist();
            foreach (var objectiveId in completedObjectives) objectiveCompleted.Invoke(objectiveId);
            DispatchPhase();
        }

        private void PublishObjective()
        {
            objectiveChanged.Invoke(ActiveObjective?.Id ?? string.Empty);
            worldAnchorChanged.Invoke(ActiveObjective?.WorldAnchorId ?? CurrentWorldAnchorId ?? string.Empty);
        }

        private void Persist()
        {
            try
            {
                var savePath = SavePath;
                Directory.CreateDirectory(Path.GetDirectoryName(savePath));
                var pending = savePath + ".tmp";
                File.WriteAllText(pending, flow.Save.ToJson());
                if (File.Exists(savePath)) File.Replace(pending, savePath, null);
                else File.Move(pending, savePath);
            }
            catch (Exception ex) when (ex is IOException || ex is UnauthorizedAccessException || ex is SerializationException)
            {
                ReportError("Não foi possível salvar o progresso da campanha: " + ex.Message);
            }
        }

        private void ReportError(string message)
        {
            Debug.LogError(message, this);
            campaignError.Invoke(message);
        }

        private void OnDisable()
        {
            if (dialogue != null)
            {
                dialogue.DialogueFinished.RemoveListener(OnDialogueFinished);
                dialogue.EndStage();
            }
            if (cutscenes != null)
            {
                cutscenes.CutsceneFinished.RemoveListener(OnCutsceneFinished);
                cutscenes.Cancel();
            }
            waitingForArrival = false;
            presentingDialogue = false;
            awaitingDecision = false;
            battleActive = false;
        }
    }
}
