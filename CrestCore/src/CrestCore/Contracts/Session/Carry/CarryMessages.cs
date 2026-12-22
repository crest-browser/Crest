namespace CrestCore.Contracts;

#region Scene

/// A point in a window, in points from its top-left corner, where a carry's
/// pointer and every frame a platform measures for it stand.
public sealed record CarryPoint(double X, double Y);

/// A row a carry passes over: a tab, a folder, or a split shown as one row,
/// named by the tab, folder or split group it shows.
public sealed record CarryRowId(SidebarRowKind Kind, Guid Id);

/// A row as a platform drew it for a carry: the Space and list it stands in,
/// where it stands in the window, the row it is drawn inside, such as a split
/// that shows its tabs as rows of their own, and the scroll region that clips
/// it. A list that makes only the rows in view still places the rest, which a
/// carry finds by identity but never aims at, so `Shown` says whether the row
/// is in view. `Holder` names the component that drew the row, or is null for
/// the window's sidebar, and `Arrangement` says how that holder orders its
/// rows.
public sealed record CarryRow(CarryRowId Key, Guid SpaceId, CarrySection Section, LayoutFrame Frame, CarryRowId? Parent,
    Guid? ScrollRegionId, bool Shown, Guid? Holder, CarryArrangement Arrangement);

/// A place a platform drew that a carried row may aim at: a list, a folder, a
/// Space, or the page's cards. `MinimumHeight` is the height an empty list
/// keeps; `SpaceId` is null for a place every Space shares; the scroll region
/// and the sidebar viewport clip it. `Holder` names the component that drew
/// it, or is null for the window's sidebar, and `Arrangement` says how that
/// holder orders the rows it shows. A list the core lays out as tiles carries
/// its `Tiles`. `ArrivingLength` is how long a row carried in from another
/// holder stands along the list, as long as a chip of a bar; null for a list
/// whose rows stand as tall as the sidebar's.
public sealed record CarryZone(CarryZoneTarget Target, LayoutFrame Frame, double MinimumHeight, Guid? SpaceId,
    Guid? ScrollRegionId, Guid? ViewportId, Guid? Holder, CarryArrangement Arrangement, CarryTiles? Tiles,
    double? ArrivingLength);

/// Something a holder draws along its line among its rows that is no row of
/// any list, as the line between a bar's saved and open tabs, which steps
/// aside with the rows around it. `Key` names it to the holder.
public sealed record CarryMark(Guid Key, Guid SpaceId, LayoutFrame Frame, Guid? Holder, CarryArrangement Arrangement);

/// The column a Space's sidebar shows in, which a carry moves into by
/// passing over it, clipped by the sidebar viewport it scrolls in.
public sealed record CarryColumn(Guid SpaceId, LayoutFrame Frame, Guid? ViewportId);

/// A scroll region or sidebar viewport, which clips what it shows.
public sealed record CarryClip(Guid Id, LayoutFrame Frame);

/// A card the page shows a tab of a Space's split in.
public sealed record CarryCard(Guid SpaceId, LayoutFrame Frame);

/// A component that draws rows for a carry, named as its rows name their
/// holder, or null for the window's sidebar, and the edge of the window it
/// stands along, from which the parts of its narrow tab rows float inward.
public sealed record CarryHolder(Guid? Id, LayoutEdge Edge);

/// The platform's measures a carry reads: the height of one sidebar row,
/// how far each folder indents its rows, the height a tile takes as a row
/// in the floating lift, and the least a tab's parts reach across a chip,
/// about its middle, so a narrow chip offers parts a pointer can pick
/// between; the least each part needs across a row to lie on it, its
/// picture and the room around it, below which a row's parts float out of
/// it; how big each part stands floated, and how far the floated parts
/// stand off their row.
public sealed record CarryMetrics(double RowHeight, double FolderIndent, double PreviewRowHeight, double PartsReach,
    double PartLength, double FloatingPartSize, double FloatingGap);

/// How a list lays out its tiles: the columns the person asked for, or none
/// for as many as fit; whether the last line's tiles fill its width; the tab
/// size the tiles take, within the sidebar's range; each tile's height, the
/// gap between tiles and the narrowest a tile stands; the run a bar or rail
/// lines them up in; the lines it holds; whether it shows every place it holds
/// and whether it opens a place for a carried tab.
public sealed record CarryTiles(int PreferredColumns, bool FillsLastLine, double Scale, double TileHeight,
    double TileSpacing, double MinimumTileWidth, CarryTileRun? Run, int? Holds, bool ShowsPlaces, bool OpensPlace);

/// A bar's or rail's run of tiles: whether it runs across, each tile's size,
/// the gap between tiles, and the lines it wraps into and the gap between
/// them.
public sealed record CarryTileRun(bool IsAcross, double TileWidth, double TileHeight, double Spacing, int Lines,
    double LineSpacing);

#endregion

#region State

/// The shape a carried tab takes over what it aims at: a sidebar row, a
/// pinned tile, the favicon a tab row takes it in by, or a page's card.
public enum CarryShape { Row, Tile, Favicon, Card }

/// Where a carried row's room opens in a list: before a row, after its last,
/// or in a list with none.
[ContractUnion]
public abstract record CarryAnchor;

/// The room opens before `Row`.
public sealed record CarryBeforeRow(CarryRowId Row) : CarryAnchor;

/// The room opens after `Row`, the list's last.
public sealed record CarryAfterRow(CarryRowId Row) : CarryAnchor;

/// The room opens in a list that shows no row.
public sealed record CarryInEmptyList() : CarryAnchor;

/// The room a carry opens in a list of a Space where it would land, where it
/// stands before the list makes room, the folders around the list, which
/// grow to hold it, and the holder that drew the list, as `Arrangement` lays
/// it out.
public sealed record CarryGap(CarrySection Section, Guid SpaceId, CarryAnchor Anchor, LayoutFrame Frame,
    IReadOnlyList<Guid> ContainingFolders, Guid? Holder, CarryArrangement Arrangement);

/// The parts of a tab's row too short across for them to lie on it, floated
/// out of it as one cluster toward the window's middle and laid along the
/// line its holder's rows run: where the cluster stands, where each part
/// stands in it, in the order the row offers them, and where the row they
/// come out of stands.
public sealed record CarryFloatingParts(LayoutFrame Frame, IReadOnlyList<LayoutFrame> Parts, LayoutFrame Row);

/// A tile layout the carry passes, which grows or shrinks by `HeightDelta`
/// as it takes or gives up a tile, moving the rows below it.
public sealed record CarryGrid(LayoutFrame Frame, double HeightDelta);

/// The tiles a Space's tile layout leaves out while a carry holds them, and
/// the slot it opens for a carried tab, which a platform lays its tiles out
/// with.
public sealed record CarryPinSlots(Guid SpaceId, IReadOnlyList<CarryRowId> LiftedIds, int? InsertionIndex);

/// How far a row moves aside, across and down, and how much longer it grows
/// along its line, as a folder's band does around room it opens: each row of
/// a holder whose rows step aside, as the core lays the carry out, and the
/// rows of the list aimed into for a carry the core cannot lay out, such as
/// one whose row was never measured.
public sealed record CarryRowShift(CarryRowId Row, double X, double Y, double Grows);

/// How far a mark a holder draws among its rows moves aside, across and
/// down, with them.
public sealed record CarryMarkShift(Guid Mark, double X, double Y);

/// A carry after one step, which a platform sends back with the next.
///
/// The carry holds `Pointer`, its last vertical `Direction` (-1, 0 or 1), the
/// carried row's frame when it began and where the pointer grabbed it, the
/// rows that ride along with it, the Space it is aimed into, what it aims at,
/// the landing the open room was laid out for, its `Layout` (null while the
/// core cannot lay it out), the shape it shows and the shape it last showed
/// over a target, the rule that refuses where it aims, and whether it has
/// entered the page's cards.
///
/// The rest is what views read, which the core works out again on every step:
/// the folder it aims into, the tab row it aims at, the split slot, the slots
/// each Space's tiles open, how the rows and marks of holders whose rows step
/// aside move, and for a carry the core cannot lay out, how rows move aside,
/// where the insertion line stands, and the room a list reserves for a row
/// arriving from another; and, for a carry let go now, the `Landing` it
/// settles in and the `Place` `PlaceSidebarLift` lands it at, null where a
/// rule refuses it or it aims at nothing.
public sealed record CarryState(CarryPoint Pointer, int Direction, LayoutFrame Lifted, CarryPoint Grab,
    IReadOnlyList<CarryRow> Carried, Guid? AimedSpaceId, CarryTarget? Target, CarryTarget? GapTarget,
    CarryLayout? Layout, CarryShape? Shape, CarryShape? LastShape, Rejection? Refusal, bool EnteredPage,
    Guid? TargetedFolderId, CarryOnTab? TabDrop, CarryIntoSplit? SplitInsertion, IReadOnlyList<CarryPinSlots> Pins,
    IReadOnlyList<CarryRowShift> Shifts, IReadOnlyList<CarryMarkShift> MarkShifts, CarryAnchor? Marker,
    double Reservation, LayoutFrame? Landing, SidebarLandingPlace? Place);

#endregion
