using CrestCore.Application;

namespace CrestCore.Contracts;

/// Narrows the current Library section to a page's exact host, or excludes it.
public sealed record FilterLibraryWebsite(
    Guid WorkspaceId, Guid WindowId, Guid SpaceId, Guid ProfileId, UtilitySurface Surface, string Host, bool Excluded) : MenuChoice {
    #region Actions - Rows

    /// The rows of a page or a download from `host` in the section `surface`,
    /// or none when it came from no website.
    internal static IReadOnlyList<MenuRow> Rows(MenuSpace scope, UtilitySurface surface, string? host) => host is null || scope.WindowId is null ? [] : [
        Row(scope, surface, host, MenuLabel.OnlyWebsite, "globe", excluded: false),
        Row(scope, surface, host, MenuLabel.ExcludeWebsite, "minus.circle", excluded: true)
    ];

    private static MenuActionRow Row(MenuSpace scope, UtilitySurface surface, string host, MenuLabel label, string symbol, bool excluded) =>
        new(new MenuNamedTitle(label, host), new SymbolMenuIcon(symbol),
            new FilterLibraryWebsite(scope.WorkspaceId, scope.WindowId!.Value, scope.Space.Id, scope.Space.ProfileId, surface, host, excluded));

    #endregion

    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (turn.WindowId != WindowId || MenuSpace.Shown(turn.App, WorkspaceId, WindowId, SpaceId, ProfileId) is null) return;
        turn.Reply(new ChooseUtilityFilter(Surface, SpaceId, ProfileId,
            new LibraryChip(LibraryField.Website, null, Host, Excluded, null, null)));
    }

    #endregion
}
