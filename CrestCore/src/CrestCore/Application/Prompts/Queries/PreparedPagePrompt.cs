using CrestCore.Application;

namespace CrestCore.Contracts;

/// Prepares a question already delivered to an Apple page presenter. The
/// native presenter can attach a sheet while the page is out of view.
public sealed record PreparedPagePrompt(Guid PageId, Guid PromptId) : Query<PromptSurface> {
    #region Actions - Answering

    internal override PromptSurface Answer(CrestApp app) {
        var prompt = app.Prompts.Prompt(PromptId);
        if (prompt.Owner is not { } owner || owner.PageId != PageId
            || app.Pages.Hosted(PageId) is not { } page || !owner.StillHolds(page)
            || !ReferenceEquals(prompt.Engine, page.Engine) || prompt.Engine.IsRetired)
            throw new Rejected(new UnknownPrompt(PromptId));
        var window = PromptWindow.Of(app, owner.WindowId);
        if (!window.Owns(owner)) throw new Rejected(new UnknownPrompt(PromptId));
        return prompt.Describe(window.Context(PromptId, owner, prompt.Address));
    }

    #endregion
}
