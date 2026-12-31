namespace CrestCore.Contracts;

/// The Library stacks unseen finished files above the latest other arrivals.
/// The badge counts the unseen records left outside that stack.
public sealed record DownloadBadgeState(
    int TotalCount,
    int NewCount,
    int DisplayedCount,
    Guid? NewestUnacknowledgedId,
    IReadOnlyList<Guid> StackedIds,
    IReadOnlyList<Guid> ListedIds,
    int LibraryBadgeCount,
    bool IsTransferring,
    bool HasLive,
    bool NeedsAttention,
    double? Progress,
    bool UsesDangerTint,
    string FanSymbol,
    UtilityText DownloadsCountLabel,
    UtilityText UnseenAccessibilityValue) {
    #region Static Variables

    private const int MaximumDisplayedCount = 99;
    /// How many new files the Library button stacks, and how many downloads
    /// its list shows.
    private const int MaximumStackedCount = 3;
    private const int MaximumListedCount = 3;
    private const string AttentionSymbol = "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90";
    private const string LiveSymbol = "arrow.down.circle";
    private const string IdleSymbol = "arrow.down.circle.fill";

    #endregion

    #region Actions - Presentation

    /// Ledger IDs are unique. Arrival order and creation time may differ
    /// when the engine restores earlier downloads.
    internal static DownloadBadgeState Of(IEnumerable<DownloadState> downloads) {
        List<DownloadState> stack = [with(capacity: MaximumStackedCount)];
        List<DownloadState> latest = [with(capacity: MaximumListedCount)];
        int totalCount = 0, newCount = 0;
        bool isTransferring = false, hasLive = false, needsAttention = false;
        Guid? newest = null;
        foreach (var item in downloads) {
            totalCount++;
            isTransferring |= item.Phase.IsTransferring;
            hasLive |= item.Phase.IsLive;
            needsAttention |= item.Phase.NeedsAttention;
            Include(latest, item, MaximumListedCount);
            if (item.IsAcknowledged) continue;
            newCount++;
            newest ??= item.Id;
            if (item.Phase.IsComplete && item.Destination is not null) Include(stack, item, MaximumStackedCount);
        }

        List<Guid> stacked = [.. stack.Select(item => item.Id)];
        List<Guid> listed = [with(capacity: MaximumListedCount), .. stacked];
        foreach (var item in latest) {
            if (listed.Count >= MaximumListedCount) break;
            if (!stacked.Contains(item.Id)) listed.Add(item.Id);
        }
        string fanSymbol = needsAttention ? AttentionSymbol : hasLive ? LiveSymbol : IdleSymbol;
        IReadOnlyList<UtilityText> unseen = newCount > 0
            ? [new UtilityCountText(UtilityLabel.NewDownloadsCount, newCount)]
            : [];

        return new(
            totalCount,
            newCount,
            Math.Min(newCount, MaximumDisplayedCount),
            newest,
            stacked,
            listed,
            Math.Min(newCount - stacked.Count, MaximumDisplayedCount),
            isTransferring,
            hasLive,
            needsAttention,
            isTransferring ? AggregateProgress(downloads) : null,
            UsesDangerTint: needsAttention,
            fanSymbol,
            new UtilityCountText(UtilityLabel.DownloadsCount, totalCount),
            UnseenAccessibilityValue: new UtilityJoinedText(TextJoinStyle.Comma, unseen));
    }

    private static void Include(List<DownloadState> newest, DownloadState item, int limit) {
        int position = newest.Count;
        while (position > 0 && newest[position - 1].CreatedAt < item.CreatedAt) position--;
        if (position == limit) return;
        if (newest.Count == limit) newest.RemoveAt(limit - 1);
        newest.Insert(position, item);
    }

    internal static double? AggregateProgress(IEnumerable<DownloadState> items) {
        double received = 0, total = 0;
        foreach (var item in items) {
            if (!item.Phase.IsTransferring) continue;
            if (item.Telemetry.TotalBytes is not { } size) return null;
            total += size;
            received += item.Telemetry.BytesReceived;
        }
        return total > 0 ? Math.Round(received / total * 100.0, MidpointRounding.AwayFromZero) / 100.0 : null;
    }

    #endregion
}
