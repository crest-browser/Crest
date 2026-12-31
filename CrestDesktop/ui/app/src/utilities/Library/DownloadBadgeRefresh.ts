import { ChangeResponder, type DownloadBadge, type DownloadsRemoved, type DownloadUpdated } from "@crest/contracts";

/** The badge counts live transfers too, but only for the profile it shows. */
export class DownloadBadgeRefresh extends ChangeResponder<DownloadBadge, boolean> {
    // #region Actions - Downloads

    public override downloadUpdated(change: DownloadUpdated, question: DownloadBadge): boolean {
        return change.row.download.profileId === question.profileId;
    }

    public override downloadsRemoved(change: DownloadsRemoved, question: DownloadBadge): boolean {
        return change.profileIds.includes(question.profileId);
    }

    // #endregion
}
