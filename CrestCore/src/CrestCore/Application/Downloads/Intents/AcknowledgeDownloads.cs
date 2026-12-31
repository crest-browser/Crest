using CrestCore.Application;

namespace CrestCore.Contracts;

/// Only a window showing the current, unlocked Library can mark its
/// downloads seen. A delayed acknowledgement cannot follow a Space switch.
public sealed record AcknowledgeDownloads(LibraryVisit Visit) : TurnIntent {
    #region Actions - Downloads

    internal override void Run(CoreTurn turn) {
        var app = turn.App;
        if (Visit.Current(app.Device) is not { } view || !view.Draft.Surface.ReadsDownloads ||
            MenuSpace.Shown(app, view.WorkspaceId, Visit.WindowId, view.Draft.SpaceId, view.Draft.ProfileId) is null) return;
        foreach (var (download, position) in app.Downloads.Ledger.AcknowledgeProfile(view.Draft.ProfileId))
            turn.Changes.Publish(app.Downloads.Published(download, position, refreshesLibrary: false));
    }

    #endregion
}
