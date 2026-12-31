using CrestCore.Application;

namespace CrestCore.Contracts;

/// Narrows the current Library section to a page's exact host, or excludes it.
public sealed record FilterLibraryWebsite(Guid WindowId, Guid ViewId, string Host, bool Excluded) : MenuChoice {
    #region Actions - Rows

    internal static IReadOnlyList<MenuRow> Rows(MenuSpace scope, UtilitySurface surface, string? host) {
        if (host is null || scope.WindowId is not { } window || WindowLibrary.Shown(scope, surface) is not { } draft) return [];
        MenuActionRow Row(MenuLabel label, string symbol, bool excluded) =>
            new(new MenuNamedTitle(label, host), new SymbolMenuIcon(symbol), new FilterLibraryWebsite(window, draft.Visit.ViewId, host, excluded));
        return [Row(MenuLabel.OnlyWebsite, "globe", false), Row(MenuLabel.ExcludeWebsite, "minus.circle", true)];
    }

    #endregion

    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (turn.WindowId != WindowId) return;
        var chip = new LibraryChip(LibraryField.Website, null, Host, Excluded, null, null);
        var intent = new EditWindowLibrary(WindowId, ViewId, null, new PickLibraryFilter(chip, FromWebsiteMenu: true));
        if (intent.Apply(turn.App.Device) is { } draft) turn.Reply(new ChooseUtilityFilter(draft));
    }

    #endregion
}
