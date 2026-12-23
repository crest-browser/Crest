using CrestCore.Contracts;

namespace CrestCore.Application;

/// The page's own buttons, Back, Forward and Reload, close together in the
/// one place the piece takes across a row, and one above another down a
/// rail. It may leave out any but the last. A button it holds stands
/// nowhere else in the layout, so the piece takes in those that do as it is
/// placed.
internal sealed class LayoutNavigation(LayoutPiece piece) : LayoutComponent(piece) {
    #region Variables

    /// The kinds of button it holds, in order: every one, where it names
    /// none.
    public override IReadOnlyList<LayoutPieceKind> Gathered =>
        Piece.Holds is { } holds ? [.. holds.Select(held => held.Kind)] : Kind.Gathers;

    /// The columns its buttons share, or one where it holds only one.
    public override int? ControlUnits => Math.Min(Kind.ControlUnits ?? 1, Math.Max(1, Gathered.Count));

    public override double LeastWidth => LayoutPieceKind.Span(ControlUnits ?? 1);

    public override int RailCells => Math.Max(1, Gathered.Count);

    #endregion

    #region Actions - Standing Down a Side

    /// Down a rail, a cell for each button.
    protected override double? FixedHeight(LayoutSizingFacts facts) =>
        facts.Form.IsRail && !facts.IsHeld ? LayoutPieceKind.Span(RailCells) : base.FixedHeight(facts);

    #endregion

    #region Actions - Held Buttons

    /// The piece naming every button it gathers where it names none, each
    /// the same every time it is named.
    public override LayoutPiece Named(IReadOnlySet<LayoutPieceKind> placed, bool showsCopyLink) => Piece.Holds is not null ? Piece : Piece with {
        Holds = [.. Kind.Gathers.Select(kind => new LayoutHeldButton(LayoutFixedIds.Held(Piece.Id, kind), kind, Leads: false, ShowsOnHover: false))]
    };

    /// The piece holding `held` too, in the order it gathers its buttons.
    public override LayoutPiece Holding(LayoutHeldButton held, int index) {
        List<LayoutHeldButton> holds = [.. (Piece.Holds ?? []).Where(button => button.Kind != held.Kind), held with { Leads = false, ShowsOnHover = false }];
        return Piece with { Holds = [.. Kind.Gathers.SelectMany(kind => holds.Where(button => button.Kind == kind))] };
    }

    public override LayoutPiece Without(Guid id) => Piece with { Holds = [.. (Piece.Holds ?? []).Where(button => button.Id != id)] };

    internal override LayoutPiece? Sparing(IReadOnlySet<LayoutPieceKind> placed) {
        if (!Gathered.Any(placed.Contains)) return Piece;
        LayoutPiece named = Named(placed, showsCopyLink: false);
        List<LayoutHeldButton> left = [.. named.Holds!.Where(button => !placed.Contains(button.Kind))];
        return left.Count > 0 ? named with { Holds = left } : null;
    }

    /// At least one button, each of those it gathers, which count as placed
    /// wherever it stands.
    internal override LayoutProblem? HeldProblem(LayoutPlace place, List<LayoutPieceKind> kinds, HashSet<Guid> identities) {
        if (Gathered.Count == 0) return LayoutProblem.NoForm;
        foreach (var held in Piece.Holds ?? []) {
            if (!identities.Add(held.Id)) return LayoutProblem.RepeatedIdentity;
            if (!Kind.Gathers.Contains(held.Kind)) return LayoutProblem.NoForm;
        }
        kinds.AddRange(Gathered);
        return null;
    }

    #endregion
}
