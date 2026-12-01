using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// Whether Crest has an active transfer, and its aggregate fraction when known.
public sealed record TaskbarDownloadProgress(bool IsTransferring, double? Progress);

#endregion

/// The app-wide download progress used by the taskbar, matching the Mac Dock's
/// weighted progress over all active transfers.
[RefreshedBy(typeof(DownloadUpdated), typeof(DownloadsRemoved))]
public sealed record TaskbarDownloads() : Query<TaskbarDownloadProgress> {
    #region Actions - Answering

    internal override TaskbarDownloadProgress Answer(CrestApp app) {
        var items = app.Downloads.Ledger.Items;
        return new(items.Any(download => download.Phase.IsTransferring), DownloadBadgeState.AggregateProgress(items));
    }

    #endregion
}
