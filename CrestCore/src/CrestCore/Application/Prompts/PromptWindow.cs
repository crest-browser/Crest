using CrestCore.Contracts;

namespace CrestCore.Application;

/// One open window as its waiting questions see it: the workspace it is over,
/// the Space it shows and the tabs it shows of it on screen. A question
/// belongs to one window, the one its owner names, and that window lists it,
/// and may answer it, exactly while it shows it: while its Space is one the
/// person may see, neither locked nor being deleted, and the window shows the
/// question's page or Space. A tab's page is shown while the window shows its
/// Space and its content shows the tab, alone or as one card of a split. A
/// Quick Window's or Peek's page, which has no tab, is shown while the window
/// hosts it, as `Pages.IsShown` reads it. A question that belongs to the
/// window rather than a page, a download's or one of a review begun from
/// Settings, is shown while the window shows its Space. A question that is
/// not shown keeps waiting and is listed again, and may be answered again,
/// once it is.
internal sealed class PromptWindow {
    #region Variables

    /// The device whose workspaces hold the window's Spaces.
    private readonly Device device;

    /// The pages the windows host.
    private readonly Pages pages;

    /// The window.
    public Guid Id { get; }

    /// The workspace the window is over.
    private readonly Guid workspaceId;

    /// The Space the window shows.
    private readonly Guid shownSpaceId;

    /// The tabs of that Space the window's content shows.
    private readonly IReadOnlySet<Guid> onScreen;

    #endregion

    #region Constructors

    private PromptWindow(Device device, Pages pages, Guid id, Guid workspaceId, Guid shownSpaceId, IReadOnlySet<Guid> onScreen) {
        this.device = device;
        this.pages = pages;
        Id = id;
        this.workspaceId = workspaceId;
        this.shownSpaceId = shownSpaceId;
        this.onScreen = onScreen;
    }

    /// The open window `windowId` names as `app` holds it now. Refused with
    /// `WindowNotOpen` for a window that is not open.
    public static PromptWindow Of(CrestApp app, Guid windowId) {
        var (workspace, space, tabs) = app.Device.OnScreen(windowId) ?? throw new Rejected(new WindowNotOpen(windowId));
        return new(app.Device, app.Pages, windowId, workspace, space, tabs.ToHashSet());
    }

    #endregion

    #region Actions - Listing

    /// Whether this window lists a question `owner` holds now, and so may
    /// answer it: the owner names this window over its workspace, in a Space
    /// the person may see, and the window shows the owner's page, or, for a
    /// question no page owns, the owner's Space.
    public bool Lists(PromptOwner owner) =>
        owner.WindowId == Id && owner.WorkspaceId == workspaceId && Space(owner.SpaceId) is not null
        && (owner.PageId is { } pageId ? Shows(pageId) : owner.SpaceId == shownSpaceId);

    /// Whether the window shows the page `pageId` names now.
    private bool Shows(Guid pageId) =>
        pages.Hosted(pageId) is { } page && page.WindowId == Id
            && (page.TabId is not { } tabId || page.SpaceId == shownSpaceId && onScreen.Contains(tabId));

    /// The question `promptId` names, which `owner` holds, as this window
    /// routes it, described by `describe` for the page address `address`.
    public RoutedPrompt Route(Guid promptId, PromptOwner owner, string? address, Func<PromptContext, PromptSurface> describe) =>
        new(promptId, owner.WindowId, owner.SpaceId, owner.PageId, describe(Context(promptId, owner, address)));

    /// What describing the question `promptId` names, which `owner` holds,
    /// reads in this window, for the page address `address`.
    public PromptContext Context(Guid promptId, PromptOwner owner, string? address) =>
        new(promptId, owner, Space(owner.SpaceId)?.Settings.Name ?? "", address, device.Platform);

    /// The Space `spaceId` names while the person may see it in this window's
    /// workspace, or null.
    internal SpaceState? Space(Guid spaceId) =>
        device.Attached(workspaceId) is { } workspace && !workspace.IsDeleting(spaceId)
            && workspace.Current.ViewedSpace(spaceId) is { } space && !workspace.IsLocked(space)
            ? space : null;

    #endregion
}
