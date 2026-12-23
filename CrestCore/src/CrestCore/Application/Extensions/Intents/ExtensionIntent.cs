using CrestCore.Application;

namespace CrestCore.Contracts;

/// A request about the extensions of one of the person's Spaces, or an
/// install of one, which the core checks against the Space before any engine
/// hears of it. Never saved or synced.
public abstract record ExtensionIntent : TurnIntent {
    #region Abstract Methods

    /// Runs the intent in the app's extensions, publishing what it changed to
    /// `changes` and handing the engine commands it causes to `issue`.
    internal abstract void Apply(Extensions extensions, ChangeFeed changes, Action<Engine, EngineCommand> issue);

    #endregion

    #region Actions - Routing

    internal sealed override void Run(CoreTurn turn) => turn.App.Extensions.Handle(this, turn.Changes, turn.Issue);

    #endregion
}
