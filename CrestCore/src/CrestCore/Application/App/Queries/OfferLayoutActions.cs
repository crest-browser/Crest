using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Every action `Layout` may hold as a button that `Search` finds, by
/// section, with what already stands in it: each command with a button that
/// this device offers. `Search` finds one as the palette does, by its names in
/// the person's language and its own; empty, it finds them all. Nothing
/// changes, so an editor asks as it draws its tray.
public sealed record OfferLayoutActions(DeviceLayout Layout, string Search) : Query<LayoutActionOffers> {
    #region Actions - Answering

    internal override LayoutActionOffers Answer(CrestApp app) {
        var query = new PaletteQuery(Search);
        return new(LayoutActionSection.Of(app.OfferedButtons().Where(command => app.Device.Searched(command).Score(query) is not null),
            Layout));
    }

    #endregion
}
