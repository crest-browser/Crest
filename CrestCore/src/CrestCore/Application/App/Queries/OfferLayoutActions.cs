using CrestCore.Application;

namespace CrestCore.Contracts;

/// Every action `Layout` may hold as a button, by section, with what already
/// stands in it: each command with a button that this platform supports.
/// Nothing changes, so an editor asks as it draws its tray.
public sealed record OfferLayoutActions(DeviceLayout Layout) : Query<LayoutActionOffers> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override LayoutActionOffers Answer(CrestApp app) => new([
        .. BrowserCommand.All.Where(command => command.Button is not null && command.SupportsPlatform(app.Device.Platform))
            .GroupBy(command => command.Section)
            .Select(section => new LayoutActionSection(section.Key, [.. section.Select(command => new LayoutActionOffer(command, Layout.Button(command)))]))
    ]);

    #endregion
}
