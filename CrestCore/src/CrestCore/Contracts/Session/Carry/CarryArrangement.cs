using CrestCore.Application;

namespace CrestCore.Contracts;

/// How a holder lays out the rows it shows, which decides the order a carried
/// row passes them in, where it lands among them, and how they make room for
/// it. Every row and zone a platform registers for a carry says how the
/// holder that drew it arranges it, so one list may run down a sidebar and
/// across a bar at once. A sidebar arranges its pinned tabs as a `Grid` and
/// every other list as a `ListDown`.
///
/// An arrangement travels as its index in `All`, so `All` is append-only.
public sealed class CarryArrangement {
    #region Static Variables

    /// Rows one under another, as a sidebar's open and saved tabs. A row is
    /// passed once the pointer is below its middle, and the rows give way
    /// down their column as a carried row leaves or arrives.
    public static readonly CarryArrangement ListDown = new(name: "listDown", runsAcross: false, givesWayDown: true,
        restingShape: CarryShape.Row, precedes: (first, second) => first.Y < second.Y,
        passes: (point, frame) => point.Y > frame.MidY, slots: (_, lifted) => CarrySlots.Down(lifted.Height));

    /// One line of tiles across, as pins in a bar. A tile is passed once the
    /// pointer is beyond its middle.
    public static readonly CarryArrangement StripAcross = new(name: "stripAcross", runsAcross: true, givesWayDown: false,
        restingShape: CarryShape.Tile, precedes: (first, second) => first.X < second.X,
        passes: (point, frame) => point.X > frame.MidX, slots: (_, lifted) => CarrySlots.Across(lifted.Width));

    /// Tiles across lines that wrap down, as a sidebar's pinned tabs. A tile
    /// is passed by a pointer below its line, or beyond its middle within it.
    public static readonly CarryArrangement Grid = new(name: "grid", runsAcross: true, givesWayDown: false,
        restingShape: CarryShape.Tile,
        precedes: (first, second) => first.Y == second.Y ? first.X < second.X : first.Y < second.Y,
        passes: (point, frame) => point.Y > frame.MaxY || (point.Y >= frame.Y && point.X > frame.MidX),
        slots: (frames, lifted) => CarrySlots.Measured(frames, lifted.Width));

    /// One line of tiles down, as pins in a rail. A tile is passed once the
    /// pointer is below its middle.
    public static readonly CarryArrangement LineDown = new(name: "lineDown", runsAcross: false, givesWayDown: false,
        restingShape: CarryShape.Tile, precedes: (first, second) => first.Y < second.Y,
        passes: (point, frame) => point.Y > frame.MidY, slots: (_, lifted) => CarrySlots.Down(lifted.Height));

    public static IReadOnlyList<CarryArrangement> All { get; } = [ListDown, StripAcross, Grid, LineDown];

    #endregion

    #region Variables

    public string Name { get; }

    /// The rows follow one another across before they move down, so an
    /// insertion line stands upright between them.
    public bool RunsAcross { get; }

    /// The rows give way down their column: a carried row's room closes where
    /// it left and opens where it would land. Other arrangements are tiles the
    /// core places with the tile layout, which makes its own room.
    public bool GivesWayDown { get; }

    /// The shape a carried tab rests in over the holder's rows.
    public CarryShape RestingShape { get; }

    private readonly Func<LayoutFrame, LayoutFrame, bool> precedes;
    private readonly Func<CarryPoint, LayoutFrame, bool> passes;
    private readonly Func<IReadOnlyList<LayoutFrame>, LayoutFrame, CarrySlots> slots;

    #endregion

    #region Constructors

    private CarryArrangement(string name, bool runsAcross, bool givesWayDown, CarryShape restingShape,
        Func<LayoutFrame, LayoutFrame, bool> precedes, Func<CarryPoint, LayoutFrame, bool> passes,
        Func<IReadOnlyList<LayoutFrame>, LayoutFrame, CarrySlots> slots) {
        Name = name;
        RunsAcross = runsAcross;
        GivesWayDown = givesWayDown;
        RestingShape = restingShape;
        this.precedes = precedes;
        this.passes = passes;
        this.slots = slots;
    }

    #endregion

    #region Actions - Lookup

    public static CarryArrangement? Named(string? name) => All.FirstOrDefault(arrangement => arrangement.Name == name);

    #endregion

    #region Actions - Ordering

    /// Whether a row at `first` comes before one at `second` in the holder.
    internal bool Precedes(LayoutFrame first, LayoutFrame second) => precedes(first, second);

    /// Whether a carry at `point` has passed a row at `frame`, so it lands
    /// after it.
    internal bool Passes(CarryPoint point, LayoutFrame frame) => passes(point, frame);

    /// The slots a run of rows at `ordered` stands in while a row the size of
    /// `lifted` passes them.
    internal CarrySlots Slots(IReadOnlyList<LayoutFrame> ordered, LayoutFrame lifted) => slots(ordered, lifted);

    #endregion
}
