using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The Dock counts all live downloads. Only transfers contribute progress.
public sealed record TaskbarDownloadProgress(int LiveCount, bool IsTransferring, double? Progress);

#endregion

/// The app-wide download progress used by the taskbar, matching the Mac Dock's
/// weighted progress over all active transfers.
[RefreshedBy(typeof(DownloadUpdated), typeof(DownloadsRemoved))]
public sealed record TaskbarDownloads() : Query<TaskbarDownloadProgress> {
    #region Actions - Answering

    internal override TaskbarDownloadProgress Answer(CrestApp app) {
        var totals = app.Downloads.Ledger.Totals;
        return new(totals.LiveCount, totals.IsTransferring, totals.Progress);
    }

    #endregion
}
