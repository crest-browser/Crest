using CrestCore.Application;

namespace CrestCore.Contracts;

/// What the cloud did with records it was sent: `Saved` them, refused them
/// because it holds a copy that is `Newer`, or no longer has the copy they were
/// saved over, which `Missing` names. `Refused` ones it did not take for a reason
/// of its own, and they are offered again only after a while or in the next
/// exchange, so one the cloud never takes holds up no other. One it never
/// answered for is named nowhere and is offered again.
///
/// The session takes every readable newer copy together. One this build cannot
/// read stands in the cloud, and this device's copy is not offered over it.
[MessageLimit(MessageLimitAttribute.SessionBytes)]
public sealed record SettleUploads(IReadOnlyList<SavedUpload> Saved, IReadOnlyList<NewerCloudCopy> Newer,
    IReadOnlyList<SyncRecordReference> Missing, IReadOnlyList<SyncRecordReference> Refused) : SyncEngineIntent {
    #region Actions - Sync

    internal override IReadOnlyList<Change> Apply(SyncExchange exchange) => exchange.Settle(this);

    #endregion
}
