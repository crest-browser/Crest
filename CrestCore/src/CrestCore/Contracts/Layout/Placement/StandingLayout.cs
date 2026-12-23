namespace CrestCore.Contracts;

#region Types

/// What a platform knows of the layout editor it draws, beyond how its
/// window draws the layout: the room down a side between two pieces, the line
/// the window's own buttons stand on, from the window's top, or null where it
/// shows none; the most pins any Space has, since every Space's pins stand in
/// their piece; how far one row of the pinned grid stands from the next and
/// the room between; and how the grid fills its rows.
public sealed record LayoutEditorFacts(
    double BlockGap, double? TitleLine, int MostPins, double PinnedPitch, double PinnedGap, LayoutPinRows PinRows);

/// The window's edge a person drags in the editor: how deep it draws, as far
/// as the pointer has taken it, and `Stop`, the depth of the last stop it has
/// room for, which what stands down a side lays out at. A bar lays out the
/// rows its layout gives it.
public sealed record LayoutStretch(LayoutEdge Edge, double Reach, double Stop);

/// A button of a group where the layout editor draws it.
public sealed record StandingButton(Guid CellId, LayoutFrame Frame);

/// A piece where the layout editor draws it: how it stands there, whether
/// `InSide`, along a side of the window; `Reach`, the room its row or its
/// column spans, which a piece that grows fills; `Grid`, the columns of its
/// row or its side, and down a wide side the first of them it stands over,
/// counting from zero, and how many; how many of a bar's rows it stands in,
/// and whether it `SharesBar`, standing in one of a bar's two; how it sizes
/// there and how a person may size it; and the buttons of a group, in order.
/// One that is `IsFolded` has no room in its row, as room that holds nothing
/// gives way first, so it stands nowhere in sight.
public sealed record StandingPiece(
    Guid Id, LayoutFrame Frame, LayoutFrame Reach, LayoutForm Form, bool InSide, LayoutGrid Grid, int FirstColumn, int Columns, int Lines,
    bool SharesBar, LayoutPieceSizing Sizing, LayoutResizing Resizing, IReadOnlyList<StandingButton> Buttons, bool IsFolded);

/// A row where the layout editor draws it: in a side, its whole band from edge
/// to edge, and in a bar or a corner, the room its pieces stand in.
public sealed record StandingRow(Guid Id, LayoutFrame Frame);

#endregion

/// A layout as its editor shows it. `Window` is how the window's edges,
/// corners and page stand there: every edge on show, each with its own pieces
/// and rows, and both sides giving way in proportion in a window too narrow
/// for them. While an edge is dragged, its frame reaches as far as it does
/// and its form and columns are those of its stop. A side's depth is its own
/// width, or that stop, before it gives way. The sizes in it are those of a
/// window that draws the layout so. `Pieces` is every piece that stands in
/// it, in the sides, then the bars, then the corners of their own, and `Rows`
/// every row, in the same order. `Landing` is where the piece a person
/// carries stands in it: its own frame, or the room its buttons take in the
/// group they went in with; null where nothing is carried, or an address
/// field holds it.
public sealed record StandingLayout(
    WindowPlacement Window, IReadOnlyList<StandingPiece> Pieces, IReadOnlyList<StandingRow> Rows, LayoutFrame? Landing);
