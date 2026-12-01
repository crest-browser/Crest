using CrestCore.Application;

namespace CrestCore.Contracts;

/// The desktop shell moved the adopted page into the native frame that closes it.
public sealed record AssignOfferedWindow(Guid PageId, Guid ShellWindowId) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) =>
        pages.Known(PageId).WindowHandoff?.Assign(ShellWindowId, turn.Changes);

    #endregion
}
