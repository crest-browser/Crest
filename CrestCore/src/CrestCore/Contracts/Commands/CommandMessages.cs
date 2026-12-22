namespace CrestCore.Contracts;

#region Models

/// The names a platform gives a folder and a group it has just made, in the
/// person's language, which the person renames at once.
public sealed record NewFolderTitles(string Folder, string Group);

/// The window, page, reading direction, and transient presentation facts a
/// platform passes when asking the core to perform a command, a Site Controls
/// action, or a menu choice. `FolderTitles` names what a menu row makes; the
/// core names it in English without them. `AgreedTabIds` are the tabs whose
/// pages the platform asked and which may all go, when it chooses a row again
/// after `PrepareTabDismissal`.
public sealed record CommandContext(
    Guid? WindowId,
    Guid? PageId,
    InterfaceLayoutDirection LayoutDirection,
    CommandPageFacts? PageFacts = null,
    int? SelectionRevision = null,
    NewFolderTitles? FolderTitles = null,
    IReadOnlyList<Guid>? AgreedTabIds = null);

/// Live page and chrome facts owned by the host window that the core does not
/// store itself, used to judge availability and step page zoom when a command
/// or Site Controls action runs.
public sealed record CommandPageFacts(
    bool HasDocument = false,
    double? CurrentZoom = null,
    bool CanToggleReaderMode = false,
    bool IsReaderModeActive = false,
    bool CanFindAgain = false,
    bool CanSearchUtility = false,
    bool HasDeveloperViewport = false,
    bool IsDeveloperModeEnabled = false,
    bool CanCapture = false,
    bool CanOpenNextExtension = false,
    bool CanAddToHomeScreen = false,
    bool CanHideToolbar = false);

#endregion

#region Changes

/// The core asks a host window (or the application when `WindowId` is null) to
/// perform `Action`.
public sealed record PlatformActionRequested(Guid? WindowId, PlatformAction Action) : Change;

#endregion
