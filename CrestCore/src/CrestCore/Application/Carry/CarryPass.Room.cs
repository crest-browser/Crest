using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class CarryPass {
    #region Actions - Room

    /// Makes room for where the carry aims: the tile layouts it leaves and
    /// enters take their new heights, and a list it would land in opens a gap
    /// there. While the pointer is over the middle of a row it may land on,
    /// the gap stays beside that row, on the side the gap is on, so the row
    /// never moves out from under the pointer.
    private void RefreshLayout() {
        if (layout is null) return;
        var next = layout.Holding(scene.Row(lift.Item.Row, lift.SpaceId)?.Frame ?? layout.SourceFrame, Metrics.RowHeight);
        var insertion = refusal is null ? target?.Insertion : null;
        List<Guid> gridSpaces = [lift.SpaceId];
        if (insertion is not null && insertion.SpaceId != lift.SpaceId) gridSpaces.Add(insertion.SpaceId);
        List<CarryGrid> grids = [];
        foreach (var spaceId in gridSpaces) {
            if (TilesIn(spaceId) is not { } tiles) continue;
            bool resizes = (spaceId == lift.SpaceId && !lift.Arrangement.GivesWayDown)
                || (insertion?.SpaceId == spaceId && !insertion.Arrangement.GivesWayDown);
            grids.Add(new(tiles.Bounds, resizes ? Math.Max(tiles.EmptyHeight, tiles.Height) - tiles.Bounds.Height : 0));
        }
        next = next with { Grids = grids, Gap = null };
        var heldGapTarget = gapTarget;
        gapTarget = null;
        if (refusal is not null) {
            layout = next;
            return;
        }
        var gapInsertion = insertion;
        var gapInsertionTarget = target;
        if (target?.LandingRow is { } rowId && layout.GapFrame is { } gap) {
            var spaceId = aimedSpaceId ?? lift.SpaceId;
            var frame = scene.Row(rowId, spaceId) is { } row ? Placed(row) : null;
            if (frame is not null && Math.Min(Math.Abs(frame.MaxY - gap.Y), Math.Abs(gap.MaxY - frame.Y)) < gap.Height / 2) {
                next = next with { Gap = layout.Gap };
                gapTarget = heldGapTarget;
            } else if (InsertionBeside(rowId, spaceId) is { } beside) {
                gapInsertion = beside;
                gapInsertionTarget = beside;
            } else {
                next = next with { Gap = layout.Gap };
                gapTarget = heldGapTarget;
            }
        }
        if (gapInsertion is not null && gapInsertion.Arrangement.GivesWayDown && Opened(gapInsertion, next) is { } opened) {
            next = next with { Gap = opened };
            gapTarget = gapInsertionTarget;
        }
        layout = next;
    }

    /// The gap `insertion` opens in its list as `next` lays the rows out:
    /// before the row it lands before, after the list's last, or in an empty
    /// list where its zone ends, or null where the list shows nowhere.
    private CarryGap? Opened(CarryInsert insertion, CarryLayout next) {
        List<CarryRow> candidates = [.. scene.Run(insertion.Section, insertion.SpaceId, insertion.Holder).Where(row => !next.Hides(row.Key))];
        CarryAnchor anchor;
        LayoutFrame frame;
        if (insertion.Before is { } beforeId && candidates.FirstOrDefault(row => row.Key == beforeId) is { } before) {
            anchor = new CarryBeforeRow(beforeId);
            frame = before.Frame;
        } else if (candidates.LastOrDefault() is { } last) {
            anchor = new CarryAfterRow(last.Key);
            frame = new(last.Frame.X, last.Frame.MaxY, last.Frame.Width, 0);
        } else if (RestingZone(zone => zone.Target.Section == insertion.Section, insertion.SpaceId,
            insertion.SpaceId == lift.SpaceId ? next.SourceFrame : ColumnFrame(insertion.SpaceId)) is { } zone) {
            anchor = new CarryInEmptyList();
            frame = new(zone.Frame.X, zone.Frame.MaxY, zone.Frame.Width, 0);
        } else {
            return null;
        }
        List<Guid> parents = [];
        var parent = insertion.Section.ParentFolderId;
        while (parent is { } id && !parents.Contains(id)) {
            parents.Add(id);
            parent = scene.Row(new CarryRowId(SidebarRowKind.Folder, id), insertion.SpaceId)?.Section.ParentFolderId;
        }
        return new CarryGap(insertion.Section, insertion.SpaceId, anchor, frame, parents);
    }

    /// The landing beside the row `rowId` on the side the open gap is on, or
    /// beside the split it is drawn in, which the lift's drop targets offer.
    private CarryInsert? InsertionBeside(CarryRowId rowId, Guid spaceId) {
        if (layout?.GapFrame is not { } gap || scene.Row(rowId, spaceId) is not { } row) return null;
        var item = row.Parent is { } parent ? scene.Row(parent, spaceId) ?? row : row;
        if (!item.Arrangement.GivesWayDown || Placed(item) is not { } frame) return null;
        List<CarryRow> candidates = [.. scene.Run(item.Section, spaceId, item.Holder)
            .Where(candidate => candidate.Key != lift.Item.Row && !rowIds.Contains(candidate.Key))];
        int position = candidates.FindIndex(candidate => candidate.Key == item.Key);
        if (position < 0) return null;
        int index = gap.MidY < frame.MidY ? position : position + 1;
        CarryInsert beside = new(item.Section, index < candidates.Count ? candidates[index].Key : null, index, spaceId, item.Holder,
            item.Arrangement);
        return lift.Targets.Refusal is not null || beside.IsOffered(lift) ? beside : null;
    }

    /// The tiles of `spaceId` as the carry lays them out, in the zone of the
    /// list it lays out as tiles nearest the lifted row's column, or null
    /// where the Space shows none.
    private CarryTileLayout? TilesIn(Guid spaceId) {
        var column = spaceId == lift.SpaceId ? scene.Row(lift.Item.Row, spaceId)?.Frame ?? SourceFrame : ColumnFrame(spaceId);
        if (column.IsEmpty
            || RestingZone(zone => zone.Tiles is not null && zone.Target.Section is not null, spaceId, column) is not { } zone
            || zone.Tiles is not { } tiles || zone.Target.Section is not { } section)
            return null;
        var ordered = scene.Run(section, spaceId, zone.Holder);
        double emptyHeight = Math.Max(zone.MinimumHeight, ordered.Count == 0 ? zone.Frame.Height : 0);
        var (liftedIds, insertionIndex) = PinSlots(spaceId);
        return new CarryTileLayout([.. ordered.Select(row => row.Key)], liftedIds, insertionIndex, tiles, zone.Frame, emptyHeight);
    }

    /// The tiles of `spaceId` a carried tab leaves out, those of the Space it
    /// left, and the slot it opens where it aims into the Space's tiles.
    private (IReadOnlySet<CarryRowId> Lifted, int? InsertionIndex) PinSlots(Guid spaceId) {
        if (!lift.Item.TakesTileSlot) return (new HashSet<CarryRowId>(), null);
        bool leaves = lift.SpaceId == spaceId;
        int? insertionIndex = target?.Insertion is { } insertion && insertion.SpaceId == spaceId && !insertion.Arrangement.GivesWayDown
            && refusal is null ? insertion.Index : null;
        if (!leaves) return (new HashSet<CarryRowId>(), insertionIndex);
        return (new HashSet<CarryRowId>(rowIds) { lift.Item.Row }, insertionIndex);
    }

    /// The zone `matches` picks for a list of `spaceId`: of those in the
    /// column at `column`, or any where the column has none, the shortest.
    private CarryZone? RestingZone(Func<CarryZone, bool> matches, Guid spaceId, LayoutFrame column) {
        List<CarryZone> matching = [.. scene.Zones.Where(zone => matches(zone) && (zone.SpaceId is null || zone.SpaceId == spaceId))];
        List<CarryZone> inColumn = [.. matching.Where(zone => zone.Frame.MaxX > column.X && zone.Frame.X < column.MaxX)];
        return (inColumn.Count == 0 ? matching : inColumn).MinBy(zone => zone.Frame.Height);
    }

    /// Where the sidebar column of `spaceId` stands, or where the lifted row
    /// stood where none shows.
    private LayoutFrame ColumnFrame(Guid spaceId) => scene.ColumnOf(spaceId) ?? SourceFrame;

    /// Where `row` stands once the rows make room, or null where the carry
    /// hides it.
    private LayoutFrame? Placed(CarryRow row) => layout is null ? row.Frame : layout.Frame(row);

    #endregion
}
