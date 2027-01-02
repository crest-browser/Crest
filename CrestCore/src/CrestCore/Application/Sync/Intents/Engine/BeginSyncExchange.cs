using CrestCore.Application;

namespace CrestCore.Contracts;

/// An engine begins an exchange with the cloud, dropping one it did not
/// finish, and asks for its first move. `Everything` has it download all the
/// cloud holds, as the person asked; an exchange that has to recover a
/// download does so anyway. Answers `SyncMoveDecided`.
public sealed record BeginSyncExchange(bool Everything) : SyncEngineIntent {
    #region Actions - Sync

    internal override IReadOnlyList<Change> Apply(SyncExchange exchange) => exchange.Begin(Everything);

    #endregion
}
