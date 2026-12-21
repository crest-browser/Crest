using CrestCore.Application;

namespace CrestCore.Contracts;

/// The middle of a tab's row, or of a split's, which folds a carry around
/// the tab or adds it to the split. The core finds these from the rows a
/// platform measured, so no platform registers one.
internal sealed record CarryTabRowZone(CarryTabDrop Drop) : CarryZoneTarget {
    #region Variables

    internal override int Specificity => 2;

    internal override bool Nests => true;

    #endregion

    #region Actions - Aiming

    internal override bool IsOffered(DropTargetList targets, Guid spaceId) => Drop.Parts(targets).Count > 0;

    internal override bool Accepts(CarryLift lift) => lift.FoldsAround(Drop.TabId);

    internal override CarryTarget? Aim(CarryAim aim, CarryZone zone) => aim.TabDropTarget(Drop);

    internal override LayoutFrame? Project(LayoutFrame frame, CarryZone zone, CarryLayout layout) =>
        layout.Hides(Drop.Row) ? null : layout.Projected(frame, zone.Holder, zone.Arrangement, containsGap: false);

    #endregion
}
