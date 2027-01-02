using CrestCore.Contracts;

namespace CrestCore.Application;

/// The person's decision precedes the system's quit, which may come from
/// outside Crest and never asks for this confirmation.
internal sealed partial class ClosePreparations {
    #region Types

    private sealed record Confirmation(QuitConfirmationAsked Question, Guid PreferenceOwner);

    #endregion

    #region Variables

    private Confirmation? confirmation;
    internal QuitConfirmationAsked? QuitConfirmation => confirmation?.Question;

    #endregion

    #region Actions - Confirming

    internal void Confirm(ConfirmQuit request, CoreTurn turn) {
        var workspace = device.Workspace(request.WorkspaceId);
        bool inWindow = device.Platform.Prompts.AnswersOnlyThroughWindows;
        if (inWindow && device.OpenWindow(request.RequestId)?.WorkspaceId != request.WorkspaceId)
            throw new Rejected(new WindowNotOpen(request.RequestId));
        if (QuitConfirmation is { } asked) {
            if (asked.RequestId == request.RequestId) return;
            if (inWindow) turn.Changes.Publish(new WindowBroughtForward(asked.RequestId));
            turn.Changes.Publish(new CloseReady(request.RequestId, Allowed: false));
            return;
        }
        if (underway is { Quits: true }) {
            RefuseWhileWaiting(underway, request.RequestId, turn, showsQuestion: true);
            return;
        }
        if (!device.Platform.SupportsQuitConfirmation || !workspace.Preferences(workspace.Current).ConfirmsQuit) {
            turn.Changes.Publish(new CloseReady(request.RequestId, Allowed: true));
            return;
        }
        var question = new QuitConfirmationAsked(turn.Ids.Next(), request.RequestId);
        confirmation = new(question, device.AppPreferenceOwner(workspace));
        turn.Changes.Publish(question);
    }

    internal void Answer(AnswerQuitConfirmation answer, CoreTurn turn) {
        if (confirmation is not { } pending || pending.Question.PromptId != answer.PromptId)
            throw new Rejected(new UnknownPrompt(answer.PromptId));
        if (answer.Quits && answer.StopsAsking)
            turn.Commit(new SetAppPreferenceSwitch(pending.PreferenceOwner, AppPreferenceSwitch.ConfirmsQuit, IsOn: false));
        SettleConfirmation(answer.Quits, turn);
    }

    private void SettleConfirmation(bool allowed, CoreTurn turn) {
        if (QuitConfirmation is not { } question) return;
        confirmation = null;
        turn.Changes.Publish(new PromptSettled(question.PromptId));
        turn.Changes.Publish(new CloseReady(question.RequestId, allowed));
    }

    #endregion
}
