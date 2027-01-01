using CrestCore.Application;

namespace CrestCore.Contracts;

/// Opens the Quick Window or Peek `Window` describes, whose page its platform
/// then opens, or already holds when `Window.PageId` names one, as a window a
/// page asked for does. A Peek takes the place of the one over the same tab.
/// Refused when the Space is not there, is being deleted or is locked.
public sealed record OpenTransientWindow(TransientWindowState Window) : TransientWindowIntent {
    #region Actions - Transient windows

    internal override void Apply(TransientWindows windows, CoreTurn turn) => windows.Open(Window, turn);

    #endregion
}
