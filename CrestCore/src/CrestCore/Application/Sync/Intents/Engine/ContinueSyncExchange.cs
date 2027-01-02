using CrestCore.Application;

namespace CrestCore.Contracts;

/// The engine finished its move and asks for the next. One whose move failed
/// ends the exchange instead, and begins another later. Answers
/// `SyncMoveDecided`. Refused with `SyncDownloadIncomplete` when even a full
/// download left something to recover.
public sealed record ContinueSyncExchange : SyncEngineIntent {
    #region Actions - Sync

    internal override IReadOnlyList<Change> Apply(SyncExchange exchange) => exchange.Continue();

    #endregion
}
