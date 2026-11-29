using CrestCore.Application;

namespace CrestCore.Contracts;

/// The menu of a page's back or forward control in the window `WindowId`, as
/// the Mac's `BrowserNavigationHistoryMenuTriggerView` builds it: the pages
/// that way, nearest first, or a note that there are none, then the full
/// history.
public sealed record NavigationHistoryMenu(Guid WindowId, Guid PageId, HistoryMenuDirection Direction) : Query<MenuAnswer> {
    #region Static Variables

    private static readonly MenuIcon PageIcon = new SymbolMenuIcon("globe");

    #endregion

    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        var entries = Direction.Entries(new PageHistoryEntries(PageId).Answer(app));
        var menu = new MenuBuilder();
        if (entries.Count == 0) menu.Add(new MenuNoteRow(Direction.EmptyLabel.Plain(), PageIcon));
        menu.Add(entries.Select(entry => new MenuActionRow(new MenuLiteralTitle(entry.Title), PageIcon,
            new HistoryEntryChoice(PageId, entry.Id))));
        var context = new CommandContext(WindowId, PageId, InterfaceLayoutDirection.LeftToRight);
        return menu.Separator()
            .Add(MenuCommandChoice.Row(app, context, ShortcutCommand.ShowHistory, MenuLabel.ShowFullHistory.Plain()))
            .Build();
    }

    #endregion
}
