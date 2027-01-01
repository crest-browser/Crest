using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person used the Quick Window `Id`, which starts its wait to archive
/// itself again. While `Held` it is the window in use and doesn't wait at all,
/// where the platform can't tell what the person does in its page.
public sealed record UseTransientWindow(Guid Id, bool Held) : TransientWindowIntent {
    #region Actions - Transient windows

    internal override void Apply(TransientWindows windows, CoreTurn turn) {
        var window = windows.Known(Id);
        window.Use(turn.Now, Held);
        windows.Wait(window, turn);
    }

    #endregion
}
