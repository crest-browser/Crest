using CrestCore.Application;

namespace CrestCore.Contracts;

/// What a Space's downloads badge and Common Lists button show for the profile
/// `ProfileId`: unseen count, aggregate transferring progress, tint, and the
/// Downloads destination symbol.
[RefreshedBy(typeof(DownloadUpdated), typeof(DownloadsAcknowledged), typeof(DownloadsRemoved))]
public sealed record DownloadBadge(Guid ProfileId) : Query<DownloadBadgeState> {
    #region Actions - Answering

    internal override DownloadBadgeState Answer(CrestApp app) {
        var ledger = app.Downloads.Ledger;
        return DownloadBadgeState.Of(ledger.Items.Where(item => item.ProfileId == ProfileId), ledger.Unseen(ProfileId));
    }

    #endregion
}
