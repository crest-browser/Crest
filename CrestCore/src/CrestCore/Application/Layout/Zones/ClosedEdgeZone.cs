using CrestCore.Contracts;

namespace CrestCore.Application;

/// The grip of an edge that is closed, at `opening`, and a little round it: a
/// piece let go there opens the edge.
internal sealed class ClosedEdgeZone(StandingOpening opening) : LayoutZone {
    #region Actions - Aiming

    public override LayoutTarget? Target(CarriedPiece carried) =>
        carried.IsOver(opening.Frame.Grown(DesignSpacing.Small.Points, DesignSpacing.Small.Points)) ? new LayoutOpenEdgeTarget(opening.Edge) : null;

    #endregion
}
