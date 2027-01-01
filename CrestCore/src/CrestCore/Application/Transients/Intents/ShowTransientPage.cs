using CrestCore.Application;

namespace CrestCore.Contracts;

/// The Quick Window or Peek `Id` shows the page `PageId`, which its platform
/// opened for it, first or again after memory pressure took the last one back.
public sealed record ShowTransientPage(Guid Id, Guid PageId) : TransientWindowIntent {
    #region Actions - Transient windows

    internal override void Apply(TransientWindows windows, CoreTurn turn) {
        var window = windows.Known(Id);
        window.Show(PageId);
        turn.Changes.Publish(new TransientWindowChanged(window.State));
    }

    #endregion
}
