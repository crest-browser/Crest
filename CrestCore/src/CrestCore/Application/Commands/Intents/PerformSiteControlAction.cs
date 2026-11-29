using CrestCore.Application;

namespace CrestCore.Contracts;

/// Runs one Site Controls `Action` in the window and page `Context` names, in
/// one turn: delegating to its `ShortcutCommand` when it wraps one, or running
/// its own behavior directly when it has no command.
public sealed record PerformSiteControlAction(SiteControlAction Action, CommandContext Context) : Intent {
    #region Actions - Routing

    internal sealed override IReadOnlyList<Change> Route(CrestApp app) => app.Turn(changes => {
        var run = CommandExecution.Create(app, Context, changes);
        run.Perform(Action);
        app.Pages.RecoverShown(changes, app.Issue);
    });

    #endregion
}
