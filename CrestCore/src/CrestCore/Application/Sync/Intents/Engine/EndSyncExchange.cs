using CrestCore.Application;

namespace CrestCore.Contracts;

/// The engine's move failed, or it stopped, so the exchange is over before
/// `SyncMove.Finish`. What was not sent still waits.
public sealed record EndSyncExchange : SyncEngineIntent {
    #region Actions - Sync

    internal override IReadOnlyList<Change> Apply(SyncExchange exchange) => exchange.End();

    #endregion
}
