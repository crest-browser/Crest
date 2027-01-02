using CrestCore.Application;

namespace CrestCore.Contracts;

/// `Records` are all the cloud holds, which the session takes at once, as
/// `MergeCloudSnapshot` does, with what arrived before them. The device store
/// notes first that a full download must recover them, since a launch may end
/// before they are taken, and forgets it once they were: they recover every
/// download that failed before. A snapshot that fails throws its rejection and
/// leaves the full download required.
[MessageLimit(MessageLimitAttribute.SessionBytes)]
public sealed record TakeWholeCloud(IReadOnlyList<SyncRecord> Records) : CloudTransportIntent {
    #region Actions - Sync

    internal override IReadOnlyList<Change> Apply(CloudTransportStore transport, Func<bool> journalHoldsUploads) =>
        transport.TakingEverything(Records);

    #endregion
}
