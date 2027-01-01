namespace CrestCore.Contracts;

/// The Library stacks unseen finished files above the latest other arrivals.
/// CountsByStackSize gives the badge for each possible number of files
/// still on disk and visible to this window, starting with none.
public sealed record DownloadBadgeState(
    int TotalCount,
    int NewCount,
    IReadOnlyList<int> CountsByStackSize,
    Guid? NewestUnacknowledgedId,
    IReadOnlyList<Guid> StackedIds,
    IReadOnlyList<Guid> ListedIds,
    bool IsTransferring,
    bool HasLive,
    bool NeedsAttention,
    double? Progress,
    bool UsesDangerTint,
    string FanSymbol,
    UtilityText DownloadsCountLabel,
    UtilityText UnseenAccessibilityValue) {
    #region Static Variables

    internal static DownloadBadgeState Empty { get; } = Of([], null, default);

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
    internal static DownloadBadgeState Of(IEnumerable<DownloadState> downloads, IReadOnlySet<Guid>? unseen, in DownloadTotals totals) {
        List<DownloadState> stack = [with(capacity: MaximumStackedCount)];
        List<DownloadState> latest = [with(capacity: MaximumListedCount)];
        int totalCount = totals.Count, newCount = unseen?.Count ?? 0;
        bool needsAttention = totals.NeedsAttention;
        Guid? newest = null;
        foreach (var item in downloads) {
            Include(latest, item, MaximumListedCount);
            if (unseen is null) continue;
            if (newest is null && unseen.Contains(item.Id)) newest = item.Id;
            if (item.Destination is not null && item.Phase.IsComplete) Include(stack, item, MaximumStackedCount, unseen);
        }

        List<Guid> stacked = [.. stack.Select(item => item.Id)];
        int[] counts = new int[stacked.Count + 1];
        for (int shown = 0; shown < counts.Length; shown++) counts[shown] = Math.Min(newCount - shown, MaximumDisplayedCount);
        List<Guid> listed = [with(capacity: MaximumListedCount), .. stacked];
        foreach (var item in latest) {
            if (listed.Count >= MaximumListedCount) break;
            if (!stacked.Contains(item.Id)) listed.Add(item.Id);
        }
        string fanSymbol = needsAttention ? AttentionSymbol : totals.LiveCount > 0 ? LiveSymbol : IdleSymbol;
        IReadOnlyList<UtilityText> labels = newCount > 0
            ? [new UtilityCountText(UtilityLabel.NewDownloadsCount, newCount)]
            : [];

        return new(
            totalCount,
            newCount,
            counts,
            newest,
            stacked,
            listed,
            totals.IsTransferring,
            totals.LiveCount > 0,
            needsAttention,
            totals.Progress,
            UsesDangerTint: needsAttention,
            fanSymbol,
            new UtilityCountText(UtilityLabel.DownloadsCount, totalCount),
            UnseenAccessibilityValue: new UtilityJoinedText(TextJoinStyle.Comma, labels));
    }

    internal DownloadBadgeState At(double? progress) => Progress == progress ? this : this with { Progress = progress };

    private static void Include(List<DownloadState> newest, DownloadState item, int limit, IReadOnlySet<Guid>? unseen = null) {
        int position = newest.Count;
        while (position > 0 && newest[position - 1].CreatedAt < item.CreatedAt) position--;
        if (position == limit || unseen?.Contains(item.Id) is false) return;
        if (newest.Count == limit) newest.RemoveAt(limit - 1);
        newest.Insert(position, item);
    }

    #endregion
}
