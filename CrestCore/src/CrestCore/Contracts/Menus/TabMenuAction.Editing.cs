using CrestCore.Application;

namespace CrestCore.Contracts;

/// The rows that share a tab, copy its address, rename it, and edit its saved
/// address and icon, as `BrowserTabOrganizationMenuContent`,
/// `BrowserTabEditActions` and `BrowserTabIconActions` offer them.
public sealed partial class TabMenuAction {
    #region Static Variables

    /// Ends the tab sharing the tab takes part in, where the platform shares
    /// tabs. Which tabs take part is the platform's to say, so the menu holds
    /// the row only when it says so.
    public static readonly TabMenuAction StopSharing = Requesting(name: "stopSharing", MenuLabel.StopSharing,
        symbol: "rectangle.slash", subject => new StopHostTabSharing(subject.Tab.Id),
        offers: subject => subject.Scope.Platform.SupportsTabSharing);

    /// Asks the Space's running share to capture this tab instead, where the
    /// platform shares tabs and the share may switch. The row carries the
    /// capture, session and revision the Space offered when it was drawn, so a
    /// menu left open sends the capture the person saw; one whose offer moved
    /// on, ended, or was replaced by another meeting's sends nothing.
    public static readonly TabMenuAction ShareThisTab = new(name: "shareThisTab", MenuLabel.ShareThisTab,
        symbol: "arrow.up.square",
        offers: subject => subject.Scope.Platform.SupportsTabSharing && SwitchToShare(subject) is not null,
        allows: subject => SwitchToShare(subject) is not null,
        perform: (subject, turn) => {
            if (turn.WindowId is { } window && SwitchToShare(subject, window) is { } share) turn.Commit(share);
        },
        pin: subject => SwitchToShare(subject) is { } offered
            ? new TabSharingSwitchPin(offered.CapturingPageId, offered.SessionId, offered.Revision)
            : null,
        stillCurrent: (subject, turn, pinned) =>
            pinned is not null && turn.WindowId is { } window
            && SwitchToShare(subject, window) is { } current
            && current.CapturingPageId == pinned.CapturingPageId && current.SessionId == pinned.SessionId
            && current.Revision == pinned.Revision);

    /// Copies the address of a tab that shows a web page, as Super Copy
    /// leaves it. A row runs only while it is enabled, so the tab has an
    /// address when it does.
    public static readonly TabMenuAction CopyLinkUrl = Requesting(name: "copyLinkUrl", MenuLabel.CopyLinkUrl, symbol: "link",
        subject => new CopyLinkUrls([CopiedLink.FromUrl(subject.Scope.App, subject.Tab.Url!, subject.Tab.DisplayTitle)]),
        offers: subject => subject.Tab.Surface.ShowsPage, enables: subject => subject.Tab.Url is not null);

    /// Starts renaming the tab where it stands.
    public static readonly TabMenuAction Rename = Requesting(name: "rename", MenuLabel.RenameTab, symbol: "pencil",
        subject => new BeginTabRename(subject.SpaceId, subject.Tab.Id));

    /// Makes the address a pinned or saved tab shows now its saved one, once
    /// it has wandered from it.
    public static readonly TabMenuAction ReplaceWithCurrentUrl = Committing(name: "replaceWithCurrentUrl",
        MenuLabel.ReplaceWithCurrentUrl, symbol: "arrow.triangle.2.circlepath",
        (subject, _) => new ReplaceSavedAddress(subject.WorkspaceId, subject.SpaceId, subject.Tab.Id),
        offers: EditsSavedAddress, enables: subject => subject.Tab.IsAwayFromSavedAddress);

    /// Takes a pinned or saved tab that has wandered back to its saved
    /// address, and its page there with it, as Return to Saved URL does for
    /// the tab a window shows.
    public static readonly TabMenuAction ReturnToSavedUrl = new(name: "returnToSavedUrl", MenuLabel.ReturnToSavedUrl,
        symbol: "arrow.uturn.backward", offers: EditsSavedAddress,
        allows: subject => subject.Tab.IsAwayFromSavedAddress
            && subject.Scope.Allows(new ReturnToSavedAddress(subject.WorkspaceId, subject.SpaceId, subject.Tab.Id)),
        perform: (subject, turn) => {
            if (!turn.TryCommit(new ReturnToSavedAddress(subject.WorkspaceId, subject.SpaceId, subject.Tab.Id), announces: false))
                return;
            if (subject.Tab.SavedAddress is { } saved && subject.Page is { } page && page.Live.PendingUrl != saved)
                turn.Commit(new LoadAddress(page.Id, saved));
        });

    /// Asks the tab's loaded page for its icon again. A row runs only while it
    /// is enabled, so the page is there when it does.
    public static readonly TabMenuAction PullNewIcon = Requesting(name: "pullNewIcon", MenuLabel.PullNewIcon,
        symbol: "arrow.clockwise.circle", subject => new RefreshHostPageIcon(subject.Page!.Id),
        offers: subject => subject.Tab.NativeContent is null, enables: subject => subject.Page is not null);

    /// Lets the tab's icon follow its page again.
    public static readonly TabMenuAction ClearIcon = Committing(name: "clearIcon", MenuLabel.ClearIcon, symbol: "xmark.circle",
        (subject, _) => new ChooseTabIcon(subject.WorkspaceId, subject.SpaceId, subject.Tab.Id, TabIconMode.Automatic, Emoji: null,
            Accent: null),
        enables: subject => !(subject.Tab.IconMode.FollowsPage && subject.Tab.FaviconUrl is null));

    /// Opens the picker that chooses the tab's icon.
    public static readonly TabMenuAction ChangeIcon = Requesting(name: "changeIcon", MenuLabel.ChangeIcon, symbol: "face.smiling",
        subject => new PickTabIcon(subject.SpaceId, subject.Tab.Id));

    #endregion

    #region Actions - Sharing

    /// The switch choosing `subject`'s row makes now, in the window the person
    /// acted in: the capture and revision the Space's offer holds, for the page
    /// the tab shows. Null when that offer names no such page, which leaves the
    /// row out and sends nothing.
    private static SwitchSharedTab? SwitchToShare(TabMenuSubject subject, Guid? windowId = null) =>
        subject.Page is { } page
            ? subject.Scope.App.Pages.TabShareSwitch(subject.WorkspaceId, subject.SpaceId, windowId ?? subject.WindowId,
                page.Id)
            : null;

    #endregion

    #region Actions - Editing

    /// Whether the tab keeps a saved address a person may edit: a pinned or
    /// saved tab with an address.
    internal static bool EditsSavedAddress(TabMenuSubject subject) => subject.Tab.SavedAddress is not null;

    #endregion
}
