using CrestCore.Application;

namespace CrestCore.Contracts;

/// A landing around the tab of the row `Row`, which offers `Parts` across its
/// width, before it, into a folder with it, or after it, of which the pointer
/// lights the `Lit`th.
public sealed record CarryOnTab(CarryRowId Row, IReadOnlyList<CarryTabPart> Parts, int Lit) : CarryTarget {
    #region Variables

    internal override CarryRowId? LandingRow => Row;

    internal override CarryOnTab? TabDrop => this;

    /// The part the pointer lights, or null when it names none.
    internal CarryTabPart? LitPart => Lit >= 0 && Lit < Parts.Count ? Parts[Lit] : null;

    #endregion

    #region Actions - Landing

    internal override bool IsOffered(CarryLift lift) => LitPart?.IsOfferedBy(lift.Targets) == true;

    internal override Rejection? Refusal(CarryLift lift, Func<SidebarLandingPlace, Rejection?> check) => null;

    internal override CarryShape? Shape(CarryShape? resting) => CarryShape.Favicon;

    internal override SidebarLandingPlace? Place(CarryLift lift) => LitPart?.Place;

    #endregion

    #region Actions - Settling

    /// On the part of the tab's row the pointer lights, the parts sharing
    /// the row's width.
    internal override LayoutFrame? Landing(CarryPass pass) {
        if (base.Landing(pass) is not { } frame) return null;
        double width = frame.Width / Math.Max(Parts.Count, 1);
        return frame with { X = frame.X + (width * Lit), Width = width };
    }

    #endregion

    #region Actions - Equality

    /// The same landing: the same row with the same part lit, whatever else
    /// the row offers.
    public bool Equals(CarryOnTab? other) => other is not null && Row == other.Row && LitPart == other.LitPart;

    public override int GetHashCode() => HashCode.Combine(Row, LitPart);

    #endregion
}
