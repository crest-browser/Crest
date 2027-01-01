using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person closed the Quick Window or Peek `Id`, or its platform did for
/// them. A Quick Window's page goes to its Space's archive. One already closed
/// changes nothing.
public sealed record CloseTransientWindow(Guid Id) : TransientWindowIntent {
    #region Actions - Transient windows

    internal override void Apply(TransientWindows windows, CoreTurn turn) {
        if (windows.State(Id) is not null) windows.Close(windows.Known(Id), TransientWindowClosing.Dismissed, turn);
    }

    #endregion
}
