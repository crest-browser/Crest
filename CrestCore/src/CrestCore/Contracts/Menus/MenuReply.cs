using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// A menu can leave work with the window or return it to the menu that asked.
internal interface IMenuRequest {
    void Deliver(CommandTurn turn);
}

/// A reply in the choosing turn's own result. Only the menu that sent
/// the choice reads it. Applying or replaying a batch never opens an editor.
public sealed record MenuReplied(Guid? WindowId, MenuReply Reply) : Change;

#endregion

/// What the menu that made a choice should do where it stands. An action
/// that can arrive later, after a page has answered, belongs to the window.
[ContractUnion(HasPerformer = true)]
public abstract record MenuReply : IMenuRequest {
    #region Actions - Delivery

    void IMenuRequest.Deliver(CommandTurn turn) => turn.Reply(this);

    #endregion
}

#region Shortcut Settings

/// Only the Settings row that chose the menu item starts its recorder or
/// asks its question. A successful clear or reset ends both.
public sealed record ShortcutRowAnswered(ShortcutRecording? Recording, ShortcutQuestion? Question) : MenuReply;

#endregion

#region Lists and Spaces

/// Filters only the Library list whose menu supplied the website.
public sealed record ChooseUtilityFilter(LibraryDraft Draft) : MenuReply;

/// Opens Settings directly on the appearance page for `SpaceId`.
public sealed record OpenSpaceAppearance(Guid SpaceId) : MenuReply;

/// Presents saved passwords for `SpaceId`.
public sealed record ShowPasswords(Guid SpaceId) : MenuReply;

/// Starts tab tidying for open tabs in `SpaceId`.
public sealed record TidyOpenTabs(Guid SpaceId) : MenuReply;

/// Shows artwork credits for Space themes and backdrops.
public sealed record ShowArtworkCredits() : MenuReply;

/// Refreshes the favicon of `PageId`.
public sealed record RefreshHostPageIcon(Guid PageId) : MenuReply;

/// Stops active tab sharing for `TabId`.
public sealed record StopHostTabSharing(Guid TabId) : MenuReply;

#endregion

#region Inline Renaming

/// Shows the name of `TabId` in `SpaceId` for editing in place; `RenameTab`
/// commits what the person types.
public sealed record BeginTabRename(Guid SpaceId, Guid TabId) : MenuReply;

/// Shows the name of `FolderId` in `SpaceId` for editing in place;
/// `RenameFolder` commits what the person types.
public sealed record BeginFolderRename(Guid SpaceId, Guid FolderId) : MenuReply;

/// Shows the name of split `GroupId` in `SpaceId` for editing in place;
/// `NameSplit` commits what the person types.
public sealed record BeginSplitGroupRename(Guid SpaceId, Guid GroupId) : MenuReply;

/// Edits a Space's name in place, or opens its appearance page first for a
/// Space the person just added. One request presents one editor.
public sealed record BeginSpaceRename(Guid SpaceId, bool OpensAppearance = false) : MenuReply;

/// Shows `Address`, the saved address of `TabId` in `SpaceId`, for typing
/// another; `EditSavedAddress` commits what the person types.
public sealed record BeginSavedAddressEdit(Guid SpaceId, Guid TabId, string Address) : MenuReply;

#endregion

#region Pickers

/// Opens the icon picker for `TabId` in `SpaceId`.
public sealed record PickTabIcon(Guid SpaceId, Guid TabId) : MenuReply;

/// Opens the icon picker for `FolderId` in `SpaceId`.
public sealed record PickFolderIcon(Guid SpaceId, Guid FolderId) : MenuReply;

/// Opens the color picker for `FolderId` in `SpaceId`.
public sealed record PickFolderColor(Guid SpaceId, Guid FolderId) : MenuReply;

/// Opens the icon picker for split `GroupId` in `SpaceId`.
public sealed record PickSplitGroupIcon(Guid SpaceId, Guid GroupId) : MenuReply;

/// Opens the color picker for split `GroupId` in `SpaceId`.
public sealed record PickSplitGroupColor(Guid SpaceId, Guid GroupId) : MenuReply;

#endregion

#region Confirmations

/// Prompts the person to confirm deleting `FolderId` in `SpaceId`.
public sealed record ConfirmDeleteFolder(Guid SpaceId, Guid FolderId) : MenuReply;

/// A Sub-Space that may take over a deleted primary's group, with the concrete
/// intent the platform sends unchanged when the person chooses it.
public sealed record SpaceDeletionSuccessor(Guid SpaceId, string Name, Intent Intent);

/// Prompts the person to confirm separating `SpaceId` from its Space group,
/// unlocking `UnlockingSpaceIds` first and then sending `Question`'s intent.
public sealed record ConfirmSeparateSpace(
    Guid SpaceId,
    IReadOnlyList<Guid> UnlockingSpaceIds,
    SettingsConfirmedCommit Question) : MenuReply;

/// Prompts the person to confirm joining `SpaceId` into the Space group led by
/// `DestinationPrimaryId`, unlocking `UnlockingSpaceIds` first, sending
/// `Question`'s intent, and showing `UpdateNotice` on the device's first group.
public sealed record ConfirmJoinSpaceGroup(
    Guid SpaceId,
    Guid DestinationPrimaryId,
    IReadOnlyList<Guid> UnlockingSpaceIds,
    SettingsConfirmedCommit Question,
    SettingsText UpdateNotice) : MenuReply;

/// Prompts the person to confirm deleting `SpaceId`, unlocking
/// `UnlockingSpaceIds` first when it hands a group over, and sending
/// `Question`'s intent or the chosen successor's intent from `Successors`
/// when a primary with Sub-Spaces goes alone.
public sealed record ConfirmDeleteSpace(
    Guid SpaceId,
    IReadOnlyList<Guid> UnlockingSpaceIds,
    SettingsConfirmedCommit Question,
    IReadOnlyList<SpaceDeletionSuccessor> Successors) : MenuReply;

/// Prompts the person to confirm deleting `SpaceId` along with its Sub-Spaces,
/// then sending `Question`'s intent.
public sealed record ConfirmDeleteSpaceWithSubSpaces(
    Guid SpaceId,
    SettingsConfirmedCommit Question) : MenuReply;

/// Starts the platform's device-owner authentication exchange
/// (`BeginUnlockingSpace` / `FinishUnlockingSpace`) showing `Reason` to unlock
/// `SpaceId`, then sends `Intent`. Shows `RelockedMessage` when the Space
/// relocked during authentication, or `FailureMessage` when changing the lock
/// fails.
public sealed record BeginSpaceLockRemoval(
    Guid SpaceId,
    SettingsText Reason,
    SettingsText FailureMessage,
    SettingsText RelockedMessage,
    Intent Intent) : MenuReply;

#endregion

#region Sidebar Selection

/// Selects the visible tabs in the named sections of `SpaceId`, or all
/// visible sidebar items, including folders, when `Sections` is null.
public sealed record SelectAllSidebarItems(Guid SpaceId, IReadOnlyList<TabPlacement>? Sections) : MenuReply;

/// Adds `TabId` to the sidebar selection in `SpaceId`.
public sealed record AddTabToSidebarSelection(Guid SpaceId, Guid TabId) : MenuReply;

/// Adds `FolderId` to the sidebar selection in `SpaceId`.
public sealed record AddFolderToSidebarSelection(Guid SpaceId, Guid FolderId) : MenuReply;

#endregion
