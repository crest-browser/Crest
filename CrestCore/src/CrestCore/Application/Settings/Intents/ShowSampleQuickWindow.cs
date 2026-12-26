using CrestCore.Application;

namespace CrestCore.Contracts;

/// Opens a Quick Window, so the person can try the window settings they chose.
/// The window in use performs it, in the Space it shows.
public sealed record ShowSampleQuickWindow : TurnIntent {
    #region Actions - Routing

    internal override void Run(CoreTurn turn) => turn.Changes.Publish(new PlatformActionRequested(WindowId: null, new OpenQuickWindow(SpaceId: null, InitialUrl: null)));

    #endregion
}
