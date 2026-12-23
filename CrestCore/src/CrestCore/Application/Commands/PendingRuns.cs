namespace CrestCore.Application;

/// The rows that wait for the platform to ask the pages they close. Several
/// may wait while one close asks, since only the platform knows which of them
/// it turns away; once none asks, none of the earlier ones is coming back.
internal sealed class PendingRuns(ClosePreparations closing) {
    #region Variables

    private readonly Dictionary<Guid, PendingRun> waiting = [];

    #endregion

    #region Actions - Waiting

    /// Holds `run` until the platform names it.
    internal void Hold(PendingRun run) {
        if (closing.Underway is null) waiting.Clear();
        waiting.Add(run.Id, run);
    }

    /// The run `id` names, which waits no longer, or null when none does.
    internal PendingRun? Take(Guid id) => waiting.Remove(id, out var run) ? run : null;

    #endregion
}
