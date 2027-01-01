using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// The Quick Windows and Peeks this device shows, and the rules both follow on
/// every platform: which one makes way for another, when one closes by itself,
/// what goes to the archive and which Space a site remembers. A platform says
/// what the person did and draws what the core answers; how one grows, drags
/// and hands its live page to a tab stays the platform's. Never saved or synced.
internal sealed class TransientWindows(Device device, Pages pages) {
    #region Static Variables

    /// The longest the core waits before it looks at the time again. A timer
    /// stands still while the device sleeps, and the time does not.
    private static readonly TimeSpan LongestWait = TimeSpan.FromMinutes(10);

    #endregion

    #region Variables

    private readonly Dictionary<Guid, TransientWindow> open = [];

    /// How long a Quick Window could go unused when the waits began.
    private TimeSpan? lifetime = device.Links.ArchivePolicy.Lifetime;

    internal Device Device => device;

    /// What the one `id` names shows, or null when none is open.
    internal TransientWindowState? State(Guid id) => open.GetValueOrDefault(id)?.State;

    #endregion

    #region Actions - Intents

    public void Handle(TransientWindowIntent intent, CoreTurn turn) => intent.Apply(this, turn);

    /// The one `id` names. Refused with `UnknownTransientWindow` when none is open.
    internal TransientWindow Known(Guid id) =>
        open.TryGetValue(id, out var window) ? window : throw new Rejected(new UnknownTransientWindow(id));

    #endregion

    #region Actions - Opening

    /// Opens one in a Space this process may show. A Peek takes the place of
    /// the one over the same tab, and where a Quick Window covers the browser
    /// window, it and that window's Peeks take each other's place.
    internal void Open(TransientWindowState state, CoreTurn turn) {
        if (open.ContainsKey(state.Id)) throw new Rejected(new DuplicateTransientWindow(state.Id));
        Present(state, RequireUsable(state.WorkspaceId, state.SpaceId).ProfileId, turn);
    }

    /// A frame of its own shows `page` as a Quick Window, which takes the
    /// frame's identity.
    internal void Present(Page page, Guid frameId, CoreTurn turn) =>
        Present(new TransientWindowState(frameId, page.WorkspaceId, page.SpaceId, TransientPresentation.QuickWindow,
            page.IsStandaloneQuickWindow ? null : page.WindowId, SourceTabId: null, Address: null, page.Id), page.ProfileId, turn);

    private void Present(TransientWindowState state, Guid profileId, CoreTurn turn) {
        foreach (var other in open.Values.Where(other => GivesWay(other.State, state)).ToArray())
            Close(other, TransientWindowClosing.Replaced, turn);
        var window = new TransientWindow(state, profileId, turn.Now);
        open[state.Id] = window;
        Wait(window, turn);
        turn.Changes.Publish(new TransientWindowChanged(state));
    }

    /// Whether `state` lies over the browser window it opened from, as a Peek
    /// always does.
    private bool CoversBrowser(TransientWindowState state) =>
        !state.Presentation.Archives || device.Platform.Pages.QuickWindowCoversBrowser;

    /// Whether `other` makes way for `opening`.
    private bool GivesWay(TransientWindowState other, TransientWindowState opening) {
        if (other.WorkspaceId != opening.WorkspaceId || other.WindowId != opening.WindowId) return false;
        if (CoversBrowser(other) && CoversBrowser(opening) && (other.Presentation.Archives || opening.Presentation.Archives)) return true;
        return opening.SourceTabId is { } tab && other.SourceTabId == tab && other.SpaceId == opening.SpaceId;
    }

    /// The Space `spaceId` names. Refused when it is not there, is being
    /// deleted or is locked.
    internal SpaceState RequireUsable(Guid workspaceId, Guid spaceId) => pages.Hosting(device.Workspace(workspaceId), spaceId);

    #endregion

    #region Actions - Activity

    /// Looks at `window` again when it may have gone unused.
    internal void Wait(TransientWindow window, CoreTurn turn) {
        if (!window.State.Presentation.Archives || window.IsHeld || lifetime is not { } allowed) {
            window.WaitOn(null);
            return;
        }
        var remaining = window.Remaining(allowed, turn.Now);
        var wait = remaining < TimeSpan.Zero ? TimeSpan.Zero : remaining < LongestWait ? remaining : LongestWait;
        window.WaitOn(turn.App.After(wait, later => LookAgain(window, later)));
    }

    /// The page `pageId` names went somewhere at `now`, which a person did or
    /// waits for, so what shows it counts as used.
    internal void PageMoved(Guid pageId, DateTimeOffset now) {
        if (Showing(pageId) is { } window) window.Use(now, window.IsHeld);
    }

    /// Closes `window` once it went unused for long enough. In a Space that
    /// can't take its page now it starts waiting again, so the page is never
    /// lost.
    private void LookAgain(TransientWindow window, CoreTurn turn) {
        if (!ReferenceEquals(open.GetValueOrDefault(window.Id), window) || lifetime is not { } allowed) return;
        if (window.Remaining(allowed, turn.Now) > TimeSpan.Zero) {
            Wait(window, turn);
            return;
        }
        try {
            RequireUsable(window.State.WorkspaceId, window.State.SpaceId);
        } catch (Rejected) {
            window.Use(turn.Now, held: false);
            Wait(window, turn);
            return;
        }
        Close(window, TransientWindowClosing.Unused, turn);
    }

    #endregion

    #region Actions - Contents

    private TransientWindow? Showing(Guid pageId) => open.Values.FirstOrDefault(window => window.State.PageId == pageId);

    /// Where `window` is: the address its page shows, or showed last, or else
    /// the one it opens.
    internal string? Address(TransientWindow window) =>
        (window.State.PageId is { } pageId ? pages.Transient(pageId)?.Address : null) ?? window.State.Address;

    /// The page of `window` a tab can keep: one that shows an address, or is
    /// on its way to one.
    internal Guid? Keepable(TransientWindow window) =>
        window.State.PageId is { } pageId && (Address(window) is not null || pages.Hosted(pageId)?.Live.IsLoading == true)
            ? pageId : null;

    /// Remembers `spaceId` for the site at `address`, when the person moved a
    /// Quick Window's page there. A Peek belongs to its tab's Space and
    /// teaches nothing.
    internal void Remember(TransientWindow window, Guid spaceId, string? address, CoreTurn turn) {
        if (window.State.Presentation.Archives && spaceId != window.State.SpaceId && address is not null)
            device.ReviseLinks(turn.Changes, links => links.Remembering(address, spaceId));
    }

    #endregion

    #region Actions - Closing

    /// Closes `window` for `reason`, and first files a Quick Window's page in
    /// its Space's archive when the reason leaves one there. A page already
    /// kept or gone, and a Space that can't take it now, leave nothing.
    internal void Close(TransientWindow window, TransientWindowClosing reason, CoreTurn turn) {
        if (reason.ArchivesPage && window.State is { Presentation.Archives: true, PageId: { } pageId } state) {
            try {
                turn.Commit(new ArchiveTransientPage(state.WorkspaceId, pageId, state.SpaceId));
            } catch (Rejected) {
                // Nothing of the page can be kept, and the window still closes.
            }
        }
        Forget(window, reason, turn.Changes.Publish);
    }

    /// The frame of the Quick Window `id` let its page go, with what belongs in
    /// the archive already there. One already closed changes nothing.
    internal void Left(Guid id, CoreTurn turn) {
        if (open.GetValueOrDefault(id) is { } window) Forget(window, TransientWindowClosing.Dismissed, turn.Changes.Publish);
    }

    private void Forget(TransientWindow window, TransientWindowClosing reason, Action<Change> publish) {
        window.WaitOn(null);
        open.Remove(window.Id);
        publish(new TransientWindowClosed(window.Id, window.State.WorkspaceId, reason));
    }

    /// The page `pageId` names closed itself, or its engine closed it, and
    /// takes what shows it along.
    internal void PageClosed(Guid pageId, CoreTurn turn) {
        if (Showing(pageId) is { } window) Close(window, TransientWindowClosing.PageClosed, turn);
    }

    #endregion

    #region Actions - Following

    /// Follows the person's archive choice, which starts every wait afresh
    /// from when each window was last used.
    internal void Follow(CoreTurn turn) {
        if (device.Links.ArchivePolicy.Lifetime is var chosen && chosen == lifetime) return;
        lifetime = chosen;
        foreach (var window in open.Values) Wait(window, turn);
    }

    /// Closes each one that lies over a browser window as that window closes.
    /// A Quick Window with a window of its own stays.
    internal void FollowWindows(CoreTurn turn) {
        foreach (var window in open.Values.Where(window => CoversBrowser(window.State)
            && window.State.WindowId is { } id && device.OpenWindow(id) is null).ToArray())
            Close(window, TransientWindowClosing.Dismissed, turn);
    }

    /// Closes each one whose Space, or whose tab for a Peek, is gone, and one
    /// whose Space browses with another profile now, which its page can't.
    internal void Prune(Action<Change> publish) {
        foreach (var window in open.Values.Where(window => !HasSource(window)).ToArray())
            Forget(window, TransientWindowClosing.SourceGone, publish);
    }

    /// The tab `putAway` names keeps its place and lets its page go, and each
    /// Peek over it in the window that asked goes with that page.
    internal void PutAway(TabPagePutAway putAway, Action<Change> publish) {
        foreach (var window in open.Values.Where(window => window.State.WorkspaceId == putAway.WorkspaceId
            && window.State.WindowId == putAway.WindowId && window.State.SpaceId == putAway.SpaceId
            && window.State.SourceTabId == putAway.TabId).ToArray())
            Forget(window, TransientWindowClosing.SourceGone, publish);
    }

    private bool HasSource(TransientWindow window) =>
        window.State is var state
            && device.Attached(state.WorkspaceId) is { } workspace && !workspace.IsDeleting(state.SpaceId)
            && workspace.Current.ViewedSpace(state.SpaceId) is { } space && space.ProfileId == window.ProfileId
            && (state.SourceTabId is not { } tab || space.Tabs.Any(held => held.Id == tab));

    #endregion
}
