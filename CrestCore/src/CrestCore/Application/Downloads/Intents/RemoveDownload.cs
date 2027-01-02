using CrestCore.Application;

namespace CrestCore.Contracts;

/// Clears one record. Files already written stay on disk; the caller refuses to
/// clear a record whose transfer it still owns.
public sealed record RemoveDownload(Guid DownloadId) : DownloadIntent {
    #region Actions - Downloads

    internal override void Apply(Downloads downloads, ChangeFeed changes) {
        if (downloads.Ledger.Remove(DownloadId) is { } removed)
            changes.Publish(new DownloadsRemoved([DownloadId], [removed.ProfileId]));
    }

    internal override void Before(EngineDownloads engineDownloads, CoreTurn turn) => engineDownloads.Remove(DownloadId, turn);

    #endregion
}
