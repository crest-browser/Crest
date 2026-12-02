using CrestCore.Application;

namespace CrestCore.Contracts;

/// Copies the Super Copy result for the panel's current document.
public sealed record CopySiteControlLink(SiteControlTarget Target) : SiteControlsIntent(Target) {
    #region Actions - Copying

    /// Dispatches the existing Copy Link command against the verified page.
    internal override void Apply(CrestApp app, Page page, ChangeFeed changes) =>
        CommandExecution.Create(app, Target.CommandContext(), changes).Perform(SiteControlAction.CopyLink);

    #endregion
}
