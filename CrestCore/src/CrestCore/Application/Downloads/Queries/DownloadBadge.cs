using CrestCore.Application;

namespace CrestCore.Contracts;

/// What a Space's downloads badge and Common Lists button show for the profile
/// `ProfileId`: unseen count, aggregate transferring progress, tint, and the
/// Downloads destination symbol.
[RefreshedBy(typeof(DownloadUpdated), typeof(DownloadsRemoved))]
public sealed record DownloadBadge(Guid ProfileId) : Query<DownloadBadgeState> {
    #region Actions - Answering

    internal override DownloadBadgeState Answer(CrestApp app) =>
        DownloadBadgeState.Of(app.Downloads.Ledger.Items.Where(download => download.ProfileId == ProfileId));

    #endregion
}
