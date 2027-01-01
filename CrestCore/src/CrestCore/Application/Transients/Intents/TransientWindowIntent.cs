using CrestCore.Application;

namespace CrestCore.Contracts;

/// An intent about a Quick Window or a Peek this device shows.
public abstract record TransientWindowIntent : TurnIntent {
    #region Abstract Methods

    /// Runs the intent on the device's Quick Windows and Peeks, publishing
    /// what it changed to the turn's changes.
    internal abstract void Apply(TransientWindows windows, CoreTurn turn);

    #endregion

    #region Actions - Routing

    internal sealed override void Run(CoreTurn turn) => turn.App.TransientWindows.Handle(this, turn);

    #endregion
}
