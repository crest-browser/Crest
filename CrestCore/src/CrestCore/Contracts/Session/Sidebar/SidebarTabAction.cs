using CrestCore.Application;

namespace CrestCore.Contracts;

/// A sidebar row's dismissal, offered by its placement and checked again on use.
public sealed class SidebarTabAction {
    #region Static Variables

    /// Keep a second click on Unload from deleting the tab it just put away.
    public const int DeleteHoldMilliseconds = 600;

    public static readonly SidebarTabAction Close = new(name: "close", "xmark", MenuLabel.CloseTab,
        SidebarChromeLabel.CloseNamedTab,
        intent: (space, window, tab) => new CloseTab(space.WorkspaceId, window, space.Space.Id, tab.Id),
        command: BrowserCommand.CloseTabOrWindow);

    public static readonly SidebarTabAction Unload = new(name: "unload", "minus", MenuLabel.UnloadTab,
        SidebarChromeLabel.UnloadNamedTab,
        intent: (space, window, tab) => new PutAwayTabs(space.WorkspaceId, window, space.Space.Id, [tab.Id]));

    public static readonly SidebarTabAction Delete = new(name: "delete", "xmark", MenuLabel.DeleteTab,
        SidebarChromeLabel.DeleteNamedTab,
        intent: (space, window, tab) => new DeleteTab(space.WorkspaceId, window, space.Space.Id, tab.Id));

    public static IReadOnlyList<SidebarTabAction> All { get; } = [Close, Unload, Delete];

    #endregion

    #region Variables

    /// The action's wire name.
    public string Name { get; }

    /// The SF Symbol a row uses for the action.
    public string Symbol { get; }

    /// The button's help.
    public MenuLabel Tooltip { get; }

    /// The button's accessible label, with the tab's displayed title as its argument.
    public SidebarChromeLabel AccessibleLabel { get; }

    /// The command that does the same to the tab the window shows, or null for one no command does.
    public BrowserCommand? Command { get; }

    private readonly Func<MenuSpace, Guid, TabState, SessionIntent> intent;

    #endregion

    #region Constructors

    private SidebarTabAction(string name, string symbol, MenuLabel tooltip, SidebarChromeLabel accessibleLabel,
        Func<MenuSpace, Guid, TabState, SessionIntent> intent,
        BrowserCommand? command = null) {
        Name = name;
        Symbol = symbol;
        Tooltip = tooltip;
        AccessibleLabel = accessibleLabel;
        this.intent = intent;
        Command = command;
    }

    #endregion

    #region Actions - Offering

    /// Rechecks the action against the current tab before applying it.
    internal void Run(CommandTurn turn, MenuSpace space, Guid windowId, TabState tab, bool loaded, bool middleClick) {
        var offered = middleClick ? tab.Placement.MiddleClick(loaded)
            : tab.Placement.Button(loaded, space.Workspace.Preferences(space.Session).UnloadedSavedTabsStay);
        if (offered != this) return;
        turn.TryCommit(intent(space, windowId, tab), announces: false);
    }

    #endregion
}
