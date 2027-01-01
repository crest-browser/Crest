namespace CrestCore.Contracts;

#region Models

/// A Quick Window or a Peek this device shows. `Id` is the one its platform
/// gave it as it opened. `WindowId` is the browser window it opened from, or
/// none for a Quick Window that stands alone, and `SourceTabId` the tab a Peek
/// covers. `Address` is where it opens its next page, or none while it is an
/// empty Quick Window, and `PageId` the page it shows, or showed last when its
/// platform unloaded that page to give memory back.
public sealed record TransientWindowState(Guid Id, Guid WorkspaceId, Guid SpaceId, TransientPresentation Presentation,
    Guid? WindowId, Guid? SourceTabId, string? Address, Guid? PageId);

#endregion

#region Changes

/// A Quick Window or a Peek opened, or moved to another Space, where its
/// platform opens a page of its own at `Window.Address`.
public sealed record TransientWindowChanged(TransientWindowState Window) : Change;

/// The Quick Window or Peek `Id` closed for `Reason`. The core already filed
/// in the archive what belongs there. Its platform takes it off the screen and
/// lets its page go, unless a tab took the page over.
public sealed record TransientWindowClosed(Guid Id, Guid WorkspaceId, TransientWindowClosing Reason) : Change;

#endregion

#region Rejections

/// No Quick Window or Peek has this identity: it closed, or never opened.
public sealed record UnknownTransientWindow(Guid Id) : Rejection;

/// A Quick Window or Peek already has this identity.
public sealed record DuplicateTransientWindow(Guid Id) : Rejection;

#endregion
