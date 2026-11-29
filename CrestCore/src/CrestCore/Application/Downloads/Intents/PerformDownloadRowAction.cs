using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person chose `Action` on the row of the download `DownloadId`, which
/// the core carries out with the action's own intent. It changes nothing when
/// the download is gone, when its row no longer offers the action, or when
/// the action is one the platform carries out itself, as opening a finished
/// file is.
public sealed record PerformDownloadRowAction(Guid DownloadId, DownloadRowAction Action) : Intent {
    #region Actions - Routing

    /// Chooses the action's intent and runs it in one turn, so the download
    /// cannot move on between the two.
    internal override IReadOnlyList<Change> Route(CrestApp app) {
        ArgumentNullException.ThrowIfNull(Action);
        return app.Turn(changes => {
            var download = app.Downloads.Ledger.Items.FirstOrDefault(item => item.Id == DownloadId);
            if (download is not null) {
                Action.IntentFor(download)?.Run(app, changes);
            }
        });
    }

    #endregion
}
