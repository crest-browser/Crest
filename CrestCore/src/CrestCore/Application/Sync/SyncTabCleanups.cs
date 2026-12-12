using System.Text.Json.Nodes;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// What a journal's `records`, by name, say of current-tab cleanup. Every
/// device cleans up by what it knows, and one that was away knows neither the
/// tabs the others used meanwhile nor a cleanup the person chose since, so a
/// cleanup closes a tab elsewhere only where its Space would have made it.
internal sealed class SyncTabCleanups(IReadOnlyDictionary<string, JsonObject> records) {
    #region Variables

    /// The cleanup each Space chose, read once as its tabs need it.
    private readonly Dictionary<Guid, CurrentTabCleanup> choices = [];

    #endregion

    #region Actions - Lifetime

    /// Until when the Space of `tab`, a tab's live record, keeps it open, in
    /// seconds since 2001.
    public double KeptUntil(SyncJournalRecord tab) =>
        Choice(tab.SpaceId).KeepsUntil(SyncPayloadType.Tab.UsedAt(SyncPayload.ValueOf(tab.Payload!))!.Value);

    /// The cleanup `space` chose, or the one a Space starts with while its
    /// record has not arrived.
    private CurrentTabCleanup Choice(Guid space) {
        if (choices.TryGetValue(space, out var known)) return known;
        var payload = records.TryGetValue(SyncRecordKind.Space.RecordName(space), out var record) ? new SyncJournalRecord(record).Payload : null;
        return choices[space] = StoredSessionCodec.DecodeCurrentTabCleanup(
            payload is null ? null : SyncPayload.ValueOf(payload)[StoredSessionCodec.Key.BrowsingPreferences]);
    }

    #endregion

    #region Actions - Conflicts

    /// Whichever of `first` and `second`, two copies of one record, is an open
    /// tab that the other says a cleanup deleted while its Space still kept it,
    /// or null when that does not decide between them. `device` is the one
    /// whose journal holds the records, the tab's archive record merged.
    public JsonObject? KeptOpen(JsonObject first, JsonObject second, Guid device) {
        var (tab, deleted) = new SyncJournalRecord(first).IsTombstone
            ? (new SyncJournalRecord(second), new SyncJournalRecord(first)) : (new SyncJournalRecord(first), new SyncJournalRecord(second));
        return tab.KindName == SyncRecordKind.Tab.Name && !tab.IsTombstone && deleted.IsTombstone
            && CleanedUpAt(deleted, device) is { } cleaned && KeptUntil(tab) >= cleaned ? tab.Json : null;
    }

    /// When a cleanup deleted the tab `deleted`, its tombstone, stands for, in
    /// seconds since 2001, or null when a person did.
    ///
    /// The tab's archive record tells more than the tombstone: earlier builds
    /// pass a cleanup they received on as an ordinary close, and a device that
    /// merges long after it cleaned up dates the tombstone by the merge. Once
    /// this device has taken the tab back out of the archive, a deletion that
    /// brings no archive record of its own is that same cleanup, however late
    /// it arrives, and closing the tab for it would leave it in neither place.
    private double? CleanedUpAt(SyncJournalRecord deleted, Guid device) {
        var reason = DeletedFor(deleted);
        if (reason.IsExplicit) return null;
        if (records.TryGetValue(SyncRecordKind.Archive.RecordName(deleted.Id), out var json)) {
            var archive = new SyncJournalRecord(json);
            if (archive.Payload is { } payload) {
                var value = SyncPayload.ValueOf(payload);
                return NativeSyncEvaluator.ArchivedFor(value).IsCleanup ? NativeSyncEvaluator.Date(value, StoredSessionCodec.Key.ArchivedAt) : null;
            }
            if (archive.Version.DeviceId == device && DeletedFor(archive) is { IsExplicit: false, IsCleanup: false }) return double.NegativeInfinity;
        }
        return reason.IsCleanup ? NativeSyncEvaluator.Date(deleted.Tombstone!, SyncJournalRecord.Key.DeletedAt) : null;
    }

    private static SyncDeletionReason DeletedFor(SyncJournalRecord deleted) =>
        SyncDeletionReason.Named(deleted.Tombstone![SyncJournalRecord.Key.Reason]!.GetValue<string>())!;

    #endregion
}
