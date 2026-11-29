using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person answered, in the window `WindowId`, the question `Answer`
/// answers, as a question that window's `WindowPromptQueue` lists says to.
/// The core runs `Answer` only while that window lists the question, by the
/// one rule `PromptWindow.Lists` keeps for both: a question waiting in
/// another window, one the window does not show now, or one that belongs to
/// no window, is refused with `PromptNotInWindow`, and one that no longer
/// waits with `UnknownPrompt`, changing nothing and keeping it waiting. A window that is not open is refused with
/// `WindowNotOpen`. A refusal names the prompt and the window only, never
/// what `Answer` carries.
public sealed record AnswerWindowPrompt(Guid WindowId, PromptIntent Answer) : Intent {
    #region Actions - Routing

    internal override IReadOnlyList<Change> Route(CrestApp app) => app.Turn(changes => {
        var window = PromptWindow.Of(app, WindowId);
        if (Owner(app, Answer.PromptId) is not { } owner || !window.Lists(owner))
            throw new Rejected(new PromptNotInWindow(Answer.PromptId, WindowId));
        Answer.Apply(app, changes);
    });

    /// Who the prompt `promptId` names belongs to, or null for one that
    /// belongs to no window. Refused with `UnknownPrompt` when no such prompt
    /// waits.
    private static PromptOwner? Owner(CrestApp app, Guid promptId) {
        if (app.Prompts.WaitingPrompts.TryGetValue(promptId, out var asked)) return asked.Owner;
        if (app.EngineDownloads.WaitingPrompts.TryGetValue(promptId, out var downloading)) return downloading.Download.Owner;
        throw new Rejected(new UnknownPrompt(promptId));
    }

    #endregion
}
