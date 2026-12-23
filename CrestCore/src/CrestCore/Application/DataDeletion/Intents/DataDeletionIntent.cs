using CrestCore.Application;

namespace CrestCore.Contracts;

/// A request to erase what the engines keep for a profile, which the core asks
/// of every registered engine, started or not. It ends with `DataDeleted`.
public abstract record DataDeletionIntent(Guid RequestId) : TurnIntent {
    #region Abstract Methods

    /// Asks every registered engine for its part of the deletion, handing it
    /// to `issue`. A deletion no engine is asked about ends at once, publishing
    /// to `changes`.
    internal abstract void Apply(DataDeletions deletions, ChangeFeed changes, Action<Engine, EngineCommand> issue);

    #endregion

    #region Actions - Access

    /// Refuses the deletion before any engine is asked, as one that would
    /// erase a locked Space's data. A deletion no lock guards refuses nothing.
    internal virtual void Guard(Device device) { }

    #endregion

    #region Actions - Routing

    internal sealed override void Run(CoreTurn turn) {
        Guard(turn.App.Device);
        turn.App.DataDeletions.Handle(this, turn.Changes, turn.Issue);
    }

    #endregion
}
