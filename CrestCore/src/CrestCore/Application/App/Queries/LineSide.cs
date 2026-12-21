using CrestCore.Application;

namespace CrestCore.Contracts;

/// `Items` down a side `Columns` columns across, in lines: each alone down a
/// rail, and down a wide side, the pieces narrower than it beside one
/// another over its columns.
public sealed record LineSide(IReadOnlyList<LayoutItem> Items, int Columns, bool InRail) : Query<LayoutSideLines> {
    #region Actions - Answering

    internal override LayoutSideLines Answer(CrestApp app) => new LayoutSideColumn(Items, Columns, InRail).Lines();

    #endregion
}
