using CrestCore.Contracts;

namespace CrestCore.Application;

/// The recent tabs each window holds while the person holds a Most Recent Tab
/// shortcut there (see `RecentTabHold`). It publishes what a window shows of
/// its hold whenever that changes, shows the tab the hold chose, and closes
/// the one the person asked to close from the list.
internal sealed class RecentTabHolds(CrestApp app) {
    #region Variables

    private readonly Dictionary<Guid, (RecentTabHold Hold, HeldRecentTabs? Published)> held = [];

    #endregion

    #region Actions - Holding

    /// Begins a hold in window `windowId` for `command`'s keys. Nothing begins
    /// while the window holds its tabs already, where the platform or the
    /// person shows no recent tabs, or with nothing to hold.
    internal void Begin(Guid windowId, BrowserCommand command, InterfaceLayoutDirection layoutDirection, CoreTurn turn) {
        var device = app.Device;
        var workspace = device.Workspace(device.Opened(windowId).WorkspaceId);
        if (held.ContainsKey(windowId) || !device.Platform.Tabs.SupportsRecentTabSwitcher
            || !workspace.Preferences(workspace.Current).ShowsRecentTabs || device.Showing(windowId, spaceId: null)?.SpaceId is not { } spaceId)
            return;
        IReadOnlyList<ShortcutBinding> bindings;
        lock (device.Gate) bindings = device.Shortcuts(turn.Offered).Bindings;
        if (RecentTabHold.Begin(windowId, spaceId, command, bindings, Items(windowId, spaceId), layoutDirection, device.Platform)
            is not { } hold)
            return;
        hold.Delay = app.After(device.Platform.Tabs.RecentTabSwitcherDelay, elapsed => Change(hold, elapsed, hold.Show));
        held[windowId] = (hold, Published: null);
        Settle(hold, turn);
    }

    /// Runs `change` on the hold of window `windowId`, if it has one, and does
    /// what came of it.
    internal void Change(Guid windowId, CoreTurn turn, Action<RecentTabHold> change) {
        if (held.TryGetValue(windowId, out var entry)) Change(entry.Hold, turn, () => change(entry.Hold));
    }

    /// Follows, at the end of a turn, what each window can switch between now.
    /// A hold ends with its window, and once the window no longer shows its
    /// Space or may no longer show it.
    internal void Follow(CoreTurn turn) {
        foreach (var (hold, _) in held.Values.ToArray()) {
            Change(hold, turn, () => {
                var now = Items(hold.WindowId, hold.SpaceId);
                if (now.Count == 0) hold.Cancel();
                else hold.Follow(now);
            });
        }
    }

    private void Change(RecentTabHold hold, CoreTurn turn, Action change) {
        if (!Holds(hold)) return;
        var closing = hold.Closing;
        change();
        if (hold is { HasEnded: false, Closing: { } item } && item != closing) Close(hold, item, turn);
        Settle(hold, turn);
    }

    /// Publishes what `hold`'s window shows of it if that changed, or that it
    /// ended, and then shows the tab it chose.
    private void Settle(RecentTabHold hold, CoreTurn turn) {
        if (!Holds(hold)) return;
        if (!hold.HasEnded) {
            if (hold.State is var state && state == held[hold.WindowId].Published) return;
            held[hold.WindowId] = (hold, state);
            turn.Changes.Publish(new HeldRecentTabsChanged(hold.WindowId, state));
            return;
        }
        held.Remove(hold.WindowId);
        hold.Delay?.Dispose();
        turn.Changes.Publish(new HeldRecentTabsChanged(hold.WindowId, Held: null));
        if (hold.Chosen is { } chosen) turn.Commit(new RevealTab(hold.WindowId, chosen.SpaceId, chosen.FocusedTabId));
    }

    private bool Holds(RecentTabHold hold) => held.TryGetValue(hold.WindowId, out var entry) && entry.Hold == hold;

    /// What window `windowId` switches between while it still shows `spaceId`,
    /// which a locked Space lists nothing of.
    private IReadOnlyList<RecentTabItem> Items(Guid windowId, Guid spaceId) =>
        app.Device.OpenWindow(windowId) is { } window && app.Device.Showing(windowId, spaceId: null)?.SpaceId == spaceId
        && Device.Available(app.Device.Workspace(window.WorkspaceId).Current, spaceId) is { } space
            ? app.Device.RecentItems(window, space, app.Pages)
            : [];

    #endregion

    #region Actions - Closing

    /// Closes the tab of `item` the way `CloseTab` closes one, once its page
    /// agreed. A window that no longer shows the hold's Space by then, or may
    /// no longer show it, keeps the tab. The Start Page `CloseTab` keeps,
    /// since only the window would be left to close, leaves the window showing
    /// no tab when it is the last item, and stays otherwise.
    private void Close(RecentTabHold hold, RecentTabItem item, CoreTurn turn) {
        var workspace = app.Device.Workspace(app.Device.Opened(hold.WindowId).WorkspaceId);
        var close = new CloseTab(workspace.WorkspaceId, hold.WindowId, item.SpaceId, item.FocusedTabId);
        try {
            if (hold.ClosesLast && Device.Refusal(workspace, close, turn.Now, app.Pages) is LastStartPage) {
                turn.Commit(new ShowTab(hold.WindowId, item.SpaceId, TabId: null));
                Answer(hold, closed: true, turn);
                return;
            }
            turn.Closing.DismissTabs(close, hold.WindowId, turn, (answering, dismissal, _) => {
                bool closes = Items(hold.WindowId, hold.SpaceId).Count > 0;
                if (closes) close.CommitDismissed(dismissal, hold.WindowId, answering);
                Answer(hold, closes, answering);
            }, kept: answering => Answer(hold, closed: false, answering));
        } catch (Rejected) {
            Answer(hold, closed: false, turn);
        }
    }

    private void Answer(RecentTabHold hold, bool closed, CoreTurn turn) =>
        Change(hold, turn, () => hold.Closed(closed, Items(hold.WindowId, hold.SpaceId)));

    #endregion
}
