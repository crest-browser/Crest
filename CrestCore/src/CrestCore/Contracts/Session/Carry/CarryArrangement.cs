using CrestCore.Application;

namespace CrestCore.Contracts;

/// How a holder lays out the rows it shows, which decides the order a carried
/// row passes them in, where it lands among them, and how they make room for
/// it. Every row and zone a platform registers for a carry says how the
/// holder that drew it arranges it, so one list may run down a sidebar and
/// across a bar at once. A sidebar arranges its pinned tabs as a `Grid` and
/// every other list as a `ListDown`, or its open tabs as `Cards` or
/// `CardsAcross`; a layout's strips arrange their pins in one line of tiles and
/// their open tabs as chips.
///
/// An arrangement travels as its index in `All`, so `All` is append-only.
public sealed class CarryArrangement {
    #region Static Variables

    /// How far past a list's ends a pointer still aims into it, which a
    /// platform holds a carried tile to its sidebar for.
    public const double AimReach = 160;

    /// How far beside a line of chips a pointer still aims into it, as a
    /// sidebar's lists take a carry that far past their trailing edge.
    private const double ChipReach = 24;

    /// The share of a card at each of its edges a carry holds over to move the
    /// card out of its way, leaving the rest of it to what the carry makes
    /// around the card.
    private const double CardEdge = 0.15;

    /// Rows one under another, as a sidebar's open and saved tabs. A row is
    /// passed once the pointer is below its middle, and the rows give way
    /// down their column as a carried row leaves or arrives, the platform
    /// laying them out again around the room the core opens.
    public static readonly CarryArrangement ListDown = new(name: "listDown", runsAcross: false, givesWay: true,
        restingShape: CarryShape.Row, axis: CarryAxis.Down, stepsAside: false, offersTabParts: true, partsAwaitRest: false,
        reachBeside: 0, holdingEdge: 0,
        precedes: (first, second) => first.Y < second.Y, passes: (point, frame) => point.Y > frame.MidY);

    /// One line of tiles across, as pins in a bar. A tile is passed once the
    /// pointer is beyond its middle.
    public static readonly CarryArrangement StripAcross = new(name: "stripAcross", runsAcross: true, givesWay: false,
        restingShape: CarryShape.Tile, axis: CarryAxis.Across, stepsAside: false, offersTabParts: false,
        partsAwaitRest: false, reachBeside: ChipReach, holdingEdge: 0, precedes: (first, second) => first.X < second.X, passes: (point, frame) => point.X > frame.MidX);

    /// Tiles across lines that wrap down, as a sidebar's pinned tabs. A tile
    /// is passed by a pointer below its line, or beyond its middle within it.
    public static readonly CarryArrangement Grid = new(name: "grid", runsAcross: true, givesWay: false,
        restingShape: CarryShape.Tile, axis: CarryAxis.Down, stepsAside: false, offersTabParts: false, partsAwaitRest: false,
        reachBeside: 0, holdingEdge: 0,
        precedes: (first, second) => first.Y == second.Y ? first.X < second.X : first.Y < second.Y,
        passes: (point, frame) => point.Y > frame.MaxY || (point.Y >= frame.Y && point.X > frame.MidX));

    /// One line of tiles down, as pins in a rail. A tile is passed once the
    /// pointer is below its middle.
    public static readonly CarryArrangement LineDown = new(name: "lineDown", runsAcross: false, givesWay: false,
        restingShape: CarryShape.Tile, axis: CarryAxis.Down, stepsAside: false, offersTabParts: false, partsAwaitRest: false,
        reachBeside: 0, holdingEdge: 0,
        precedes: (first, second) => first.Y < second.Y, passes: (point, frame) => point.Y > frame.MidY);

    /// Chips side by side, as a bar's open tabs. A chip is passed once the
    /// pointer is beyond its middle, and the chips step aside along their line
    /// as a carried chip leaves or arrives, each where the core places it; the
    /// middle of each tab's chip takes a carry around the tab once the pointer
    /// rests there, since a carry along the line crosses every chip's middle.
    public static readonly CarryArrangement ChipsAcross = new(name: "chipsAcross", runsAcross: true, givesWay: true,
        restingShape: CarryShape.Row, axis: CarryAxis.Across, stepsAside: true, offersTabParts: true, partsAwaitRest: true,
        reachBeside: ChipReach, holdingEdge: 0,
        precedes: (first, second) => first.X < second.X, passes: (point, frame) => point.X > frame.MidX);

    /// Chips one under another, as a rail's open tabs. A chip is passed once
    /// the pointer is below its middle, and the chips step aside down their
    /// line as a carried chip leaves or arrives, each where the core places
    /// it; the middle of each tab's chip takes a carry around the tab once
    /// the pointer rests there, its parts floating out beside the chip.
    public static readonly CarryArrangement ChipsDown = new(name: "chipsDown", runsAcross: false, givesWay: true,
        restingShape: CarryShape.Row, axis: CarryAxis.Down, stepsAside: true, offersTabParts: true, partsAwaitRest: true,
        reachBeside: ChipReach, holdingEdge: 0,
        precedes: (first, second) => first.Y < second.Y, passes: (point, frame) => point.Y > frame.MidY);

    /// Equal cards across lines that wrap down, each a tab, a split or a
    /// folder, as a sidebar draws its open tabs with pictures. The core places
    /// them with the tile layout, in as many columns as the list asks for, and
    /// each moves as far as the core says. No card moves as a carry passes: one
    /// moves out of the way of a carry that rests over its edge, and resting
    /// further in opens what the carry makes around the card.
    public static readonly CarryArrangement Cards = new(name: "cards", runsAcross: true, givesWay: false,
        restingShape: CarryShape.Row, axis: CarryAxis.Down, stepsAside: true, offersTabParts: true, partsAwaitRest: true,
        reachBeside: ChipReach, holdingEdge: CardEdge, precedes: Grid.precedes, passes: Grid.passes);

    /// Equal cards in one line across that scrolls by itself, as a sidebar
    /// draws its open tabs with one card in the middle. They give way as
    /// `Cards` do, and the line still stands in the sidebar's column, so it
    /// moves down as the lists over it grow. The first card and the last rest
    /// far from the sides, so the room beside them aims into the line as far as
    /// the room over it does.
    public static readonly CarryArrangement CardsAcross = new(name: "cardsAcross", runsAcross: true, givesWay: false,
        restingShape: CarryShape.Row, axis: CarryAxis.Down, stepsAside: true, offersTabParts: true, partsAwaitRest: true,
        reachBeside: AimReach, holdingEdge: CardEdge, precedes: StripAcross.precedes, passes: StripAcross.passes);

    public static IReadOnlyList<CarryArrangement> All { get; } =
        [ListDown, StripAcross, Grid, LineDown, ChipsAcross, ChipsDown, Cards, CardsAcross];

    #endregion

    #region Variables

    public string Name { get; }

    /// The rows follow one another across before they move down, so an
    /// insertion line stands upright between them.
    public bool RunsAcross { get; }

    /// The rows give way along their line: a carried row's room closes where
    /// it left and opens where it would land. Other arrangements are tiles the
    /// core places with the tile layout, which makes its own room.
    public bool GivesWay { get; }

    /// The rows hold still as a carry passes them, and one moves out of its way
    /// only once the carry rests over the row's edge, so a platform counts no
    /// rest while what lies under the pointer scrolls.
    public bool MovesOnRest => HoldingEdge > 0;

    /// The shape a carried tab rests in over the holder's rows.
    public CarryShape RestingShape { get; }

    /// The way the rows follow one another.
    internal CarryAxis Axis { get; }

    /// The rows step aside as far as the core says, rather than the platform
    /// laying them out again around the room the core opens.
    internal bool StepsAside { get; }

    /// The middle of each tab's row takes a carry around the tab, making a
    /// split or a folder with it.
    internal bool OffersTabParts { get; }

    /// A tab's parts open only once the pointer rests over its middle, as
    /// parts that float out of a row too short for them always do.
    internal bool PartsAwaitRest { get; }

    /// How far beside its line a list still takes a carry the pointer has
    /// taken past it.
    internal double ReachBeside { get; }

    /// The share of a row's width and height at each of its edges a carry
    /// rests over to move the row out of its way, or nothing for rows that
    /// move as the carry passes them.
    internal double HoldingEdge { get; }

    /// The platform lays the rows out as tiles around the slot the core opens
    /// among them, as pinned tabs are.
    internal bool OpensTileSlot => !GivesWay && !StepsAside;

    private readonly Func<LayoutFrame, LayoutFrame, bool> precedes;
    private readonly Func<CarryPoint, LayoutFrame, bool> passes;

    #endregion

    #region Constructors

    private CarryArrangement(string name, bool runsAcross, bool givesWay, CarryShape restingShape, CarryAxis axis,
        bool stepsAside, bool offersTabParts, bool partsAwaitRest, double reachBeside, double holdingEdge,
        Func<LayoutFrame, LayoutFrame, bool> precedes, Func<CarryPoint, LayoutFrame, bool> passes) {
        Name = name;
        RunsAcross = runsAcross;
        GivesWay = givesWay;
        RestingShape = restingShape;
        Axis = axis;
        StepsAside = stepsAside;
        OffersTabParts = offersTabParts;
        PartsAwaitRest = partsAwaitRest;
        ReachBeside = reachBeside;
        HoldingEdge = holdingEdge;
        this.precedes = precedes;
        this.passes = passes;
    }

    #endregion

    #region Actions - Ordering

    /// Whether a row at `first` comes before one at `second` in the holder.
    internal bool Precedes(LayoutFrame first, LayoutFrame second) => precedes(first, second);

    /// Whether a carry at `point` has passed a row at `frame`, so it lands
    /// after it.
    internal bool Passes(CarryPoint point, LayoutFrame frame) => passes(point, frame);

    #endregion
}
