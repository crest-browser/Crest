using CrestCore.Application;

namespace CrestCore.Contracts;

/// Whether the back and forward histories of the persistent workspace's tabs
/// are on disk as they are now, once they are: it writes what changed and
/// waits, so a platform asks it away from its main thread. False when one
/// could not be written since the core opened.
public sealed record FinishTabHistories : Query<TabHistoriesSaved> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override TabHistoriesSaved Answer(CrestApp app) => new(app.FinishTabHistories());

    #endregion
}
