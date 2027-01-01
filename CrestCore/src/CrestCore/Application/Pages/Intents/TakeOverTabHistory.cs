using CrestCore.Application;

namespace CrestCore.Contracts;

/// Hands the core what an earlier version of the platform's app kept on disk
/// itself for the tab `TabId` of `SpaceId`, which showed `Url`: the back and
/// forward history the core gave it as `Archive`, and `State`, what `Engine`
/// needs to bring its own history back. The core keeps them with the tab's
/// history from now on. A tab whose history the core already keeps stays as it
/// is, and so does one a Space no longer holds; what this build cannot read is
/// left out. Only the persistent workspace keeps histories.
public sealed record TakeOverTabHistory(Guid WorkspaceId, Guid SpaceId, Guid TabId, string Url, byte[]? Archive, EngineKind? Engine,
    byte[]? State) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, CoreTurn turn) {
        if (WorkspaceId != pages.Device.PersistentWorkspace) return;
        var state = Engine is { } engine && State is { Length: > 0 } bytes ? new KeptTabPages.KeptState(engine, new(Url, bytes)) : null;
        var history = PageHistory.Unarchive(Archive);
        if (history is null && state is not null) {
            history = new();
            history.Report(state.Engine, [new PageHistoryEntry(turn.Ids.Next(), Url, Title: "")], current: 0);
        }
        if (history is not null) pages.Histories?.TakeOver(SpaceId, TabId, new(history, state));
    }

    #endregion
}
