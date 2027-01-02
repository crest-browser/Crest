using CrestCore.Application;

namespace CrestCore.Contracts;

/// An intent from a sync engine, which only carries records between the core
/// and the cloud. The core decides what an engine sends and in what order,
/// what a newer copy in the cloud means, and what is left alone, so every
/// engine behaves the same; see `SyncExchange`.
///
/// An engine sends one from its own thread, never the host's. Refused with
/// `NoStoredSession` or `StoredSessionClosed` as a `CloudSyncIntent` is. The
/// answer carries `CloudTransportChanged` with the state it left.
public abstract record SyncEngineIntent : Intent {
    #region Abstract Methods

    /// Runs the intent on the exchange, saving what it changed before it returns.
    internal abstract IReadOnlyList<Change> Apply(SyncExchange exchange);

    #endregion

    #region Actions - Routing

    /// Runs on the engine's thread, outside the app's turns.
    internal sealed override IReadOnlyList<Change> Route(CrestApp app) => Apply(app.SyncExchange);

    #endregion
}
