using CrestCore.Application;

namespace CrestCore.Contracts;

/// The commands the address field `FieldId` may still take a button for in
/// `Layout`, by section: each this platform supports that the layout places
/// nowhere, while the field has room for another. Nothing changes, so an
/// editor asks as it offers them.
public sealed record OfferFieldButtons(DeviceLayout Layout, Guid FieldId) : Query<FieldButtonOffers> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override FieldButtonOffers Answer(CrestApp app) =>
        new(Layout.Pieces().FirstOrDefault(piece => piece.Id == FieldId)?.Component is { } field
            ? [.. BrowserCommand.All.Where(command => command.SupportsPlatform(app.Device.Platform) && field.Takes(command, Layout))] : []);

    #endregion
}
