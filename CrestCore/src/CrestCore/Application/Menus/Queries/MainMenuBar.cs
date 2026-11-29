using CrestCore.Application;

namespace CrestCore.Contracts;

/// Crest's part of the menu bar over the window `WindowId` and the page
/// `PageId` it shows, as the Mac's `BrowserMacMenuBar` lays it out: the
/// application's menu, each `ShortcutMenu` with its commands in groups, the
/// Page menu led by Translate Page and ended by a row for each engine the page
/// may move to, then Help. The platform keeps its own standard menus and
/// items around these, such as text editing, windows and full screen.
/// `PageFacts` are the page's live facts the commands read, and whether the
/// device can check for updates now (`CanCheckForUpdates`) is the platform's
/// to say. A platform without a menu bar answers no rows.
public sealed record MainMenuBar(Guid? WindowId, Guid? PageId, CommandPageFacts? PageFacts = null, bool CanCheckForUpdates = true)
    : Query<MenuAnswer> {
    #region Static Variables

    /// What the application menu is called: the product's name, which no
    /// language changes.
    private const string ProductName = "Crest";

    #endregion

    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        if (!app.Device.Platform.SupportsMenuBar) return new([]);
        var context = new CommandContext(WindowId, PageId, InterfaceLayoutDirection.LeftToRight, PageFacts);
        var subject = new MenuBarSubject(app, context);
        var menu = new MenuBuilder()
            .Submenu(new MenuLiteralTitle(ProductName), new SymbolMenuIcon("app"), crest => crest
                .Add(AppMenuAction.About.Row(subject))
                .Add(AppMenuAction.CheckForUpdates.Row(subject, CanCheckForUpdates))
                .Separator()
                .Add(AppMenuAction.Settings.Row(subject))
                .Add(AppMenuAction.StopAllAgents.Row(subject)));
        foreach (var shortcuts in ShortcutMenu.All) {
            menu.Submenu(new MenuShortcutMenuTitle(shortcuts), new SymbolMenuIcon("filemenu.and.selection"), commands => {
                if (shortcuts == ShortcutMenu.Page) commands.Add(AppMenuAction.TranslatePage.Row(subject));
                foreach (var group in shortcuts.Groups)
                    commands.Separator().Add(group.Select(command => MenuCommandChoice.Row(app, context, command)));
                if (shortcuts == ShortcutMenu.Page) commands.Separator().Add(OpenInEngineChoice.Rows(subject));
            });
        }
        return menu.Submenu(MenuLabel.Help, "questionmark.circle", help => help.Add(AppMenuAction.GettingStarted.Row(subject)))
            .Build();
    }

    #endregion
}
