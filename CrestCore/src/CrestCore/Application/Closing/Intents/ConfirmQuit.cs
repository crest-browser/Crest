using CrestCore.Application;

namespace CrestCore.Contracts;

/// Starts a quit the person asked for in `WorkspaceId`. A `CloseReady`
/// allowing this request means to ask the system to quit, which still has
/// to prepare the pages and downloads with `PrepareToQuit`. System quits
/// skip this question. Where only windows answer, `RequestId` is the window.
public sealed record ConfirmQuit(Guid RequestId, Guid WorkspaceId) : CloseIntent(RequestId) {
    #region Actions - Closing

    internal override void Apply(ClosePreparations preparations, CoreTurn turn) => preparations.Confirm(this, turn);

    #endregion
}
