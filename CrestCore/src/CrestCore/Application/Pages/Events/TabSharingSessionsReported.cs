using CrestCore.Application;

namespace CrestCore.Contracts;

/// The reporting page's complete live tab capture snapshot. Its sequence is
/// increasing for the lifetime of the hosted page, including empty reports.
public sealed record TabSharingSessionsReported(Guid PageId, long Sequence,
    IReadOnlyList<TabSharingSessionFact> Sessions) : PageEvent(PageId) {
    #region Actions - Pages

    internal override void Apply(Pages pages, Page page, PageTurn turn) =>
        pages.ReportTabSharing(page.Engine, page, Sequence, Sessions, turn.Changes);

    internal override void Apply(Pages pages, Engine engine, PageTurn turn) {
        if (!ReferenceEquals(pages.Engines.Registered(engine.Kind), engine)) return;
        base.Apply(pages, engine, turn);
    }

    #endregion
}
