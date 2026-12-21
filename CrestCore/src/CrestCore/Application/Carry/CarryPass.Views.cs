using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class CarryPass {
    #region Actions - Zones

    /// The zones of `spaceId` a carry may aim at, where they stand once the
    /// rows make room: each list of tiles over the whole of its tile layout,
    /// every zone clipped to what its scroll region and viewport show, a list
    /// reaching past its sidebar's trailing edge, and the middle of each tab
    /// row in view.
    private List<CarryZone> VisibleZones(Guid spaceId, CarryTileLayout? tiles) {
        List<CarryZone> result = [];
        foreach (var zone in scene.Zones) {
            if (zone.SpaceId is { } zoneSpaceId && zoneSpaceId != spaceId) continue;
            LayoutFrame? frame = zone.Target.Section is not null && !zone.Arrangement.GivesWayDown && tiles is not null
                && zone.Frame.Intersects(tiles.Bounds)
                ? tiles.Bounds with { Height = Math.Max(tiles.Height, tiles.EmptyHeight) }
                : layout is null ? zone.Frame : zone.Target.Project(zone.Frame, zone, layout);
            if (frame is null) continue;
            if (zone.ScrollRegionId is { } regionId) {
                if (scene.ScrollRegion(regionId) is not { } region) continue;
                frame = frame.Intersection(region);
            }
            if (zone.ViewportId is { } viewportId) {
                if (scene.Viewport(viewportId) is not { } viewport) continue;
                frame = frame?.Intersection(viewport);
                if (frame is null || frame.IsEmpty) continue;
                if (zone.Target.Section is not null) frame = frame with { Width = viewport.MaxX + ExitBuffer - frame.X };
            }
            if (frame is null || frame.IsEmpty) continue;
            result.Add(zone with { Frame = frame });
        }
        foreach (var (drop, row) in CarryTabDrop.In(scene.Shown(spaceId))) {
            if (Placed(row) is not { } placed) continue;
            LayoutFrame? frame = CarryAim.NestingFrame(placed);
            if (row.ScrollRegionId is { } regionId) {
                if (scene.ScrollRegion(regionId) is not { } region) continue;
                frame = frame.Intersection(region);
            }
            if (frame is null || frame.IsEmpty) continue;
            result.Add(new CarryZone(new CarryTabRowZone(drop), frame, MinimumHeight: 0, spaceId, ScrollRegionId: null,
                ViewportId: null, row.Holder, row.Arrangement, Tiles: null));
        }
        return result;
    }

    #endregion

    #region Actions - Views

    /// The carry as views read it.
    private CarryState State() {
        var insertion = target?.Insertion;
        return new(pointer, direction, lifted, grab, carried, aimedSpaceId, target, gapTarget, layout, shape, lastShape, refusal,
            enteredPage, target?.TargetedFolderId, target?.TabDrop, target?.SplitInsertion, Pins(insertion),
            layout is null && insertion is not null ? Shifts(insertion) : [], layout is null ? Marker(insertion) : null,
            Reservation(insertion), Landing(), refusal is null ? target?.Place(lift) : null);
    }

    /// Where a carry let go now settles: where its landing stands once the
    /// rows make room, or where the carried row stood while it aims at
    /// nothing. Null where a rule refuses the landing, and where it settles
    /// on no row, as on a Space or among the page's cards.
    private LayoutFrame? Landing() {
        if (refusal is not null) return null;
        return target is null ? scene.Row(lift.Item.Row, lift.SpaceId)?.Frame : target.Landing(this);
    }

    /// Where the room `insertion` opens stands: the gap a list that gives way
    /// down opens, or the slot its Space's tiles open.
    internal LayoutFrame? Room(CarryInsert insertion) =>
        insertion.Arrangement.GivesWayDown ? layout?.GapFrame : TilesIn(insertion.SpaceId)?.GapFrame();

    /// Where the row `id` of the Space the carry aims into stands once the
    /// rows make room, or null where it shows nowhere or the carry hides it.
    internal LayoutFrame? Settled(CarryRowId id) => scene.Row(id, aimedSpaceId ?? lift.SpaceId) is { } row ? Placed(row) : null;

    /// The slots the tiles of the Space the lift left, and of the Space it
    /// aims into, leave out and open.
    private IReadOnlyList<CarryPinSlots> Pins(CarryInsert? insertion) {
        List<Guid> spaceIds = [lift.SpaceId];
        if (insertion is not null && insertion.SpaceId != lift.SpaceId) spaceIds.Add(insertion.SpaceId);
        List<CarryPinSlots> result = [];
        foreach (var spaceId in spaceIds) {
            var (liftedIds, insertionIndex) = PinSlots(spaceId);
            if (liftedIds.Count > 0 || insertionIndex is not null) result.Add(new(spaceId, [.. liftedIds], insertionIndex));
        }
        return result;
    }

    /// The rows of the list a carry the core cannot lay out aims into, its
    /// own row left out, and the place in that list the carried row stood.
    private (IReadOnlyList<CarryRow> Candidates, int DraggedSlot, IReadOnlyList<CarryRow> Ordered) Order(CarryInsert insertion) {
        var ordered = scene.Run(insertion.Section, insertion.SpaceId, insertion.Holder);
        List<CarryRow> candidates = [.. ordered.Where(row => row.Key != lift.Item.Row)];
        int dragged = ordered.ToList().FindIndex(row => row.Key == lift.Item.Row);
        return (candidates, dragged < 0 ? candidates.Count : dragged, ordered);
    }

    /// How the rows of a list that gives way down move aside for a carry the
    /// core cannot lay out, slot by slot.
    private IReadOnlyList<CarryRowShift> Shifts(CarryInsert insertion) {
        if (!insertion.Arrangement.GivesWayDown) return [];
        var (candidates, draggedSlot, ordered) = Order(insertion);
        var slots = insertion.Arrangement.Slots([.. ordered.Select(row => row.Frame)], lifted);
        List<CarryRowShift> result = [];
        for (int index = 0; index < candidates.Count; index++) {
            var moved = slots.Displacement(index, draggedSlot, insertion.Index);
            if (moved.X != 0 || moved.Y != 0) result.Add(new(candidates[index].Key, moved.X, moved.Y));
        }
        return result;
    }

    /// Where the insertion line stands for a carry the core cannot lay out,
    /// in a list that gives way down: before the row it lands before, after
    /// the last, or at the top of a list with no other row.
    private CarryAnchor? Marker(CarryInsert? insertion) {
        if (insertion is null || !insertion.Arrangement.GivesWayDown) return null;
        var (candidates, _, _) = Order(insertion);
        if (candidates.Count == 0) return new CarryInEmptyList();
        return insertion.Index < candidates.Count ? new CarryBeforeRow(candidates[insertion.Index].Key)
            : new CarryAfterRow(candidates[^1].Key);
    }

    /// The room a list running down reserves under its rows for a row
    /// arriving from another list, while the core cannot lay the carry out.
    private double Reservation(CarryInsert? insertion) =>
        layout is null && insertion is not null && (insertion.Section != lift.Section || insertion.SpaceId != lift.SpaceId)
            && !insertion.Arrangement.RunsAcross ? Math.Max(0, lifted.Height) : 0;

    #endregion
}
