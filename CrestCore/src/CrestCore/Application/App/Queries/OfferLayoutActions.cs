using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Every action `Layout` may hold as a button that `Search` finds, by
/// section, with what already stands in it: each command with a button that
/// this device offers. `Search` finds one as the palette does, by the names
/// `Names` gives it in the person's language and by its own; empty, it finds
/// them all. Nothing changes, so an editor asks as it draws its tray.
public sealed record OfferLayoutActions(DeviceLayout Layout, string Search, IReadOnlyList<PaletteCommandAlias> Names) : Query<LayoutActionOffers> {
    #region Actions - Answering

    internal override LayoutActionOffers Answer(CrestApp app) {
        var query = new PaletteQuery(Search);
        var names = Names.ToLookup(alias => alias.Command);
        return new(LayoutActionSection.Of(app.OfferedButtons().Where(command =>
            new PaletteCommand(command).Named(names[command].FirstOrDefault()).Score(query, searchesTerms: true) is not null), Layout));
    }

    #endregion
}
