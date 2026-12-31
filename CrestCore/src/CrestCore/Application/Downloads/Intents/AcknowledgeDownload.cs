using CrestCore.Application;

namespace CrestCore.Contracts;

/// Opening or dragging away one download's file from the Library button
/// acknowledges that record alone, so the next new file rises to the top of
/// the button's stack.
public sealed record AcknowledgeDownload(Guid DownloadId) : DownloadIntent {
    #region Actions - Downloads

    internal override void Apply(Downloads downloads, ChangeFeed changes) {
        if (downloads.Ledger.Acknowledge(DownloadId) is { } download) downloads.Updated(download, changes, refreshesLibrary: false);
    }

    #endregion
}
