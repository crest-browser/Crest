using CrestCore.Application;

namespace CrestCore.Contracts;

/// Whether the person quits and stops the downloads in progress. Quitting
/// stops each on its engine, and the quit goes once the engines report them
/// stopped, or after a few seconds without word; keeping on browsing leaves
/// them running.
public sealed record AnswerQuitWithDownloads(Guid PromptId, bool Quits) : PromptIntent(PromptId) {
    #region Actions - Closing

    internal override void Apply(CrestApp app, ChangeFeed changes) {
        var turn = new CoreTurn(app, changes);
        if (app.ClosePreparations.QuitPromptId != PromptId) throw new Rejected(new UnknownPrompt(PromptId));
        if (Quits) app.ClosePreparations.StopDownloads(turn);
        else app.ClosePreparations.Finish(allowed: false, turn);
    }

    #endregion
}
