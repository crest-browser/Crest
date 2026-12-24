using CrestCore.Contracts;

namespace CrestCore.Application;

/// The address field `field`, which holds a button among its own, at its start
/// or its end, whichever half the pointer is over. Near its ends the pointer
/// stays its row's, so a button still lands beside the field.
internal sealed class AddressFieldZone(StandingPiece field) : LayoutZone {
    #region Static Variables

    /// How far in from the field's ends a button still lands beside it.
    private const double EndReach = 14;

    #endregion

    #region Actions - Aiming

    public override LayoutTarget? Target(CarriedPiece carried) {
        var leads = carried.Pointer.X < field.Frame.MidX;
        if (field.Form.IsRail || carried.Piece.Held(leads) is null || !carried.IsOver(field.Frame.Grown(-EndReach, 0))) return null;
        var held = (carried.Layout.Piece(field.Id)?.Holds ?? []).Where(button => button.Leads == leads && button.Id != carried.Piece.Id)
            .Select(button => button.Id).ToHashSet();
        return new LayoutFieldTarget(field.Id, leads,
            field.Buttons.Count(button => held.Contains(button.CellId) && carried.Pointer.X > button.Frame.MidX));
    }

    #endregion
}
