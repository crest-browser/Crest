using CrestCore.Application;

namespace CrestCore.Contracts;

/// The reload button's options for the page shown in a desktop window.
public sealed record ReloadMenu(CommandContext Context) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        var subject = new CommandMenuSubject(new(app, Context));
        if (subject.Place.CommandPage is null) return new([]);

        // Use the site command so clearing a site also works outside developer mode.
        var clear = SiteControlAction.ClearCookiesAndReload;
        var row = subject.Row(BrowserCommand.ClearSiteCookies, new MenuSiteControlActionTitle(clear));
        return new MenuBuilder()
            .Add(subject.Row(BrowserCommand.ReloadPage, new MenuSiteControlActionShortTitle(SiteControlAction.ReloadPage)))
            .Add(subject.Row(BrowserCommand.ReloadFromOrigin, new MenuSiteControlActionTitle(SiteControlAction.ReloadIgnoringCache)))
            .Separator()
            .Add(row is MenuActionRow action ? action with { Icon = new SymbolMenuIcon(clear.Symbol) } : row)
            .Build();
    }

    #endregion
}
