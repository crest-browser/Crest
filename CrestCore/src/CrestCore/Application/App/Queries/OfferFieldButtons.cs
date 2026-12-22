using CrestCore.Application;

namespace CrestCore.Contracts;

/// The kinds of button the address field `FieldId` may still take in
/// `Layout`, in the editor's order: each one-cell command the layout places
/// nowhere, while the field has room for another. Nothing changes, so an
/// editor asks as it offers them.
public sealed record OfferFieldButtons(DeviceLayout Layout, Guid FieldId) : Query<FieldButtonOffers> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override FieldButtonOffers Answer(CrestApp app) =>
        new(Layout.Pieces().FirstOrDefault(piece => piece.Id == FieldId)?.Component.Offers(Layout) ?? []);

    #endregion
}
