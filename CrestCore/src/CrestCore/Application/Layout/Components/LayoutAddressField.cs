using CrestCore.Contracts;

namespace CrestCore.Application;

/// The address field: a field as tall as a row's fields, wide enough for
/// the buttons it holds beyond its least width. It holds buttons at its two
/// ends, each a one-cell command the layout doesn't place elsewhere, each
/// kept at its edge or shown over the address on hover. Down a rail it is a
/// button that shows none of them.
internal sealed class LayoutAddressField(LayoutPiece piece) : LayoutComponent(piece) {
    #region Static Variables

    /// The most buttons a field holds.
    public const int MostHeld = 6;

    /// The Site Controls a field holds at its end while a page's prompts ask
    /// from it though it names none, as where the layout's own stand in a
    /// bar that hides.
    public static readonly LayoutHeldButton AskingSiteControls =
        new(new("8E1B6C1A-3F0D-4C52-9A0B-5D1B2E7C4F12"), LayoutPieceKind.SiteControls, Leads: false, ShowsOnHover: false);

    /// Today's Site Controls and Copy Link, which a field that names no
    /// buttons of its own holds at its end, the same each time, so an edit
    /// made to one stays attached to it.
    private static readonly LayoutHeldButton TodaysSiteControls =
        new(new("8E1B6C1A-3F0D-4C52-9A0B-5D1B2E7C4F10"), LayoutPieceKind.SiteControls, Leads: false, ShowsOnHover: false);
    private static readonly LayoutHeldButton TodaysCopyLink =
        new(new("8E1B6C1A-3F0D-4C52-9A0B-5D1B2E7C4F11"), LayoutPieceKind.CopyLink, Leads: false, ShowsOnHover: false);

    #endregion

    #region Variables

    /// The buttons it holds, in order: those at its start from the edge in,
    /// then those at its end from the address out.
    private IReadOnlyList<LayoutHeldButton> Held => Piece.Holds ?? [];

    /// The least width, widened for each button it holds in view beyond the
    /// first, in whole designed columns.
    public override double LeastWidth {
        get {
            var kept = Held.Count(held => !held.ShowsOnHover);
            if (kept <= 1) return Kind.MinimumWidth;
            var gap = LayoutGrid.DesignedGap;
            var columns = LayoutGrid.Columns(reaching: Kind.MinimumWidth + (kept - 1) * HeldButtonReach, gap);
            return columns * LayoutGrid.DesignedColumn + (columns - 1) * gap;
        }
    }

    #endregion

    #region Actions - Held Buttons

    /// The field holding today's buttons at its end where it names none of
    /// its own: Copy Link where `showsCopyLink`, then the Site Controls,
    /// each unless the layout places one of its own.
    public override LayoutPiece Named(IReadOnlySet<LayoutPieceKind> placed, bool showsCopyLink) {
        if (Piece.Holds is not null) return Piece;
        List<LayoutHeldButton> holds = [];
        if (showsCopyLink && !placed.Contains(LayoutPieceKind.CopyLink)) holds.Add(TodaysCopyLink);
        if (!placed.Contains(LayoutPieceKind.SiteControls)) holds.Add(TodaysSiteControls);
        return Piece with { Holds = holds };
    }

    /// Each kind of one-cell command the layout places nowhere, standing or
    /// held, while the field has room for another, in the editor's order.
    public override IReadOnlyList<LayoutPieceKind> Offers(DeviceLayout layout) {
        if (Held.Count >= MostHeld) return [];
        var placed = layout.Pieces().SelectMany(piece => (piece.Holds ?? []).Select(held => held.Kind).Append(piece.Kind)).ToHashSet();
        return [.. LayoutPieceGroup.All.SelectMany(group => group.Members).Where(kind => kind.FitsInField && !placed.Contains(kind))];
    }

    /// The field holding `held` at the end it leads from, `index` places in
    /// among the buttons there: at its start counted from the edge, at its
    /// end from the address. Past them it goes last at its start, or last at
    /// its end.
    public override LayoutPiece Holding(LayoutHeldButton held, int index) {
        var holds = Held.ToList();
        var end = holds.Select((button, at) => (button, at)).Where(entry => entry.button.Leads == held.Leads).Select(entry => entry.at).ToList();
        var at = index >= 0 && index < end.Count ? end[index] : end.Count > 0 ? end[^1] + 1 : held.Leads ? 0 : holds.Count;
        holds.Insert(at, held);
        return Piece with { Holds = holds };
    }

    /// The field with its button `id` at its start when `leads`, or else at
    /// its end, floating over the address when `showsOnHover`. One moved to
    /// the field's other end goes nearest the address: after the last at its
    /// start, or before the first at its end.
    public override LayoutPiece Setting(Guid id, bool leads, bool showsOnHover) {
        if (Held.FirstOrDefault(button => button.Id == id) is not { } held) return Piece;
        var set = held with { Leads = leads, ShowsOnHover = showsOnHover };
        if (held.Leads == leads) return Piece with { Holds = [.. Held.Select(button => button.Id == id ? set : button)] };
        var holds = Held.Where(button => button.Id != id).ToList();
        var trailing = holds.FindIndex(button => !button.Leads);
        holds.Insert(leads ? holds.FindLastIndex(button => button.Leads) + 1 : trailing >= 0 ? trailing : holds.Count, set);
        return Piece with { Holds = holds };
    }

    public override LayoutPiece Without(Guid id) => Piece with { Holds = [.. Held.Where(button => button.Id != id)] };

    /// No more than `MostHeld`, each a one-cell button no other names. Down
    /// a rail the field is a button that shows none, so they count as
    /// placed nowhere there.
    internal override LayoutProblem? HeldProblem(LayoutPlace place, List<LayoutPieceKind> kinds, HashSet<Guid> identities) {
        if (Held.Count > MostHeld) return LayoutProblem.TooManyPieces;
        foreach (var held in Held) {
            if (!identities.Add(held.Id)) return LayoutProblem.RepeatedIdentity;
            if (!held.Kind.FitsInField) return LayoutProblem.NoForm;
            if (!place.InRail) kinds.Add(held.Kind);
        }
        return null;
    }

    #endregion

    #region Actions - Standing Down a Side

    /// A field tall down a wide side, and a cell down a rail.
    protected override double StandingHeight(bool inRail, int columns, LayoutColumnFacts facts) =>
        inRail ? LayoutPieceKind.UnitPoints : LayoutPieceKind.FieldPoints;

    public override double LeastColumnHeight(double height, bool inRail, double tabRowPitch) => height;

    #endregion

    #region Actions - Placing

    public override LayoutPlacement Place(LayoutSlot slot) =>
        Placed(slot, slot.Given.CenteredDown(LayoutPieceKind.FieldPoints), radius: slot.ChipRadius);

    #endregion
}
