import type * as Actions from "@crest/contracts";
import { RefreshPageIcon, SettingsSpaceTab } from "@crest/contracts";

import { SpaceBoardState } from "../../library/SpaceBoard/SpaceBoardState.svelte";
import type { Session } from "../../Session";
import type { WindowSettings } from "../../settings/WindowSettings";
import type { SpaceQuestions } from "../../spaces/SpaceQuestions.svelte";
import type { UtilityPresentation } from "../../utilities/UtilityPresentation.svelte";
import type { WindowSidebar } from "../Sidebar/WindowSidebar.svelte";
import { PageTabSharing } from "../TabStatus/PageTabSharing.svelte";

// #region Types

/** Getting Started has a real sidebar over practice pages, without the rest of the window. */
interface BrowserMenus {
    readonly settings: WindowSettings;
    readonly spaces: SpaceQuestions;
    readonly utilities: UtilityPresentation;
}

// #endregion

/** Receives the replies to this presenter's choices, after the core has committed the change. */
export class WindowMenuReplies implements Actions.MenuReplyPerformer {
    // #region Variables

    private readonly session: Session;
    private readonly sidebar: WindowSidebar;
    private readonly parts: BrowserMenus | undefined;

    /** The sidebar a row's rename starts in: the Space manager's cards while it shows, else the window's. */
    private get renamingSidebar(): WindowSidebar {
        const board = this.parts && SpaceBoardState.of(this.session);
        return (board?.isPresented && board.sidebar) || this.sidebar;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, sidebar: WindowSidebar, parts?: BrowserMenus) {
        this.session = session;
        this.sidebar = sidebar;
        this.parts = parts;
    }

    // #endregion

    // #region Actions - Sidebar

    public beginTabRename(action: Actions.BeginTabRename): void {
        this.renamingSidebar.renameTab(action.spaceId, action.tabId);
    }

    public beginFolderRename(action: Actions.BeginFolderRename): void {
        this.renamingSidebar.renameFolder(action.spaceId, action.folderId);
    }

    public beginSplitGroupRename(action: Actions.BeginSplitGroupRename): void {
        this.renamingSidebar.renameSplitGroup(action.spaceId, action.groupId);
    }

    public beginSavedAddressEdit(action: Actions.BeginSavedAddressEdit): void {
        this.neverOffered(action);
    }

    public confirmDeleteFolder(action: Actions.ConfirmDeleteFolder): void {
        this.sidebar.confirmDeleteFolder(action.spaceId, action.folderId);
    }

    public pickTabIcon(action: Actions.PickTabIcon): void {
        this.sidebar.chooseTabIcon(action.spaceId, action.tabId);
    }

    public pickFolderIcon(action: Actions.PickFolderIcon): void {
        this.sidebar.chooseFolderLook(action.spaceId, action.folderId, false);
    }

    public pickFolderColor(action: Actions.PickFolderColor): void {
        this.sidebar.chooseFolderLook(action.spaceId, action.folderId, true);
    }

    public pickSplitGroupIcon(action: Actions.PickSplitGroupIcon): void {
        this.sidebar.chooseSplitLook(action.spaceId, action.groupId, false);
    }

    public pickSplitGroupColor(action: Actions.PickSplitGroupColor): void {
        this.sidebar.chooseSplitLook(action.spaceId, action.groupId, true);
    }

    public selectAllSidebarItems(action: Actions.SelectAllSidebarItems): void {
        this.sidebar.selectAll(action.spaceId, action.sections);
    }

    public addTabToSidebarSelection(action: Actions.AddTabToSidebarSelection): void {
        this.sidebar.addTabToSelection(action.spaceId, action.tabId);
    }

    public addFolderToSidebarSelection(action: Actions.AddFolderToSidebarSelection): void {
        this.sidebar.addFolderToSelection(action.spaceId, action.folderId);
    }

    // #endregion

    // #region Actions - Spaces

    /**
     * Windows names a Space on its own page of Settings, which opens with its
     * name ready to edit: beside its card in the Space manager, where the
     * platform has one, as the Mac's new Space opens there.
     */
    public beginSpaceRename(action: Actions.BeginSpaceRename): void {
        if (!this.editInSpaceManager(action.spaceId, true)) {
            this.parts?.settings.renameSpace(action.spaceId, action.opensAppearance);
        }
    }

    /** Edit Space…: the Space's settings beside its card in the Space manager, as the Mac's `presentSpaceSettings`. */
    public openSpaceAppearance(action: Actions.OpenSpaceAppearance): void {
        if (!this.editInSpaceManager(action.spaceId, false)) this.parts?.settings.openSpaceAppearance(action.spaceId);
    }

    /**
     * Opens the Space manager with the Space's settings beside its card, its
     * name ready to type where `names`, as the Mac's sidebar opens a Space's
     * settings; answers whether the platform has a Space manager to open.
     */
    private editInSpaceManager(spaceId: string, names: boolean): boolean {
        const board = SpaceBoardState.of(this.session);
        if (!board || !this.session.platform.supportsSpaceManager) return false;
        if (names) board.editNew(spaceId);
        else board.edit(spaceId, SettingsSpaceTab.appearance);
        board.present();
        return true;
    }

    public showArtworkCredits(_action: Actions.ShowArtworkCredits): void {
        this.parts?.spaces.showCredits();
    }

    public showPasswords(action: Actions.ShowPasswords): void {
        this.parts?.settings.openPasswords(action.spaceId);
    }

    /** Only the shortcut row's own menu scope can receive this reply. */
    public shortcutRowAnswered(_action: Actions.ShortcutRowAnswered): void {
        throw new Error("A shortcut row reply needs its Settings editor.");
    }

    public tidyOpenTabs(action: Actions.TidyOpenTabs): void {
        this.neverOffered(action);
    }

    public confirmSeparateSpace(action: Actions.ConfirmSeparateSpace): void {
        this.parts?.spaces.confirmSeparation(action);
    }

    public confirmJoinSpaceGroup(action: Actions.ConfirmJoinSpaceGroup): void {
        this.parts?.spaces.confirmJoin(action);
    }

    public confirmDeleteSpace(action: Actions.ConfirmDeleteSpace): void {
        this.parts?.spaces.confirmDeletion(action);
    }

    public confirmDeleteSpaceWithSubSpaces(action: Actions.ConfirmDeleteSpaceWithSubSpaces): void {
        this.parts?.spaces.confirmGroupDeletion(action);
    }

    public beginSpaceLockRemoval(action: Actions.BeginSpaceLockRemoval): void {
        this.parts?.spaces.removeLock(action);
    }

    // #endregion

    // #region Actions - Pages and Library

    public refreshHostPageIcon(action: Actions.RefreshHostPageIcon): void {
        if (this.parts)
            void this.session.core.request(RefreshPageIcon({ pageId: action.pageId })).catch(() => undefined);
    }

    public stopHostTabSharing(action: Actions.StopHostTabSharing): void {
        if (this.parts) PageTabSharing.shared.stopTab(this.session, action.tabId);
    }

    public chooseUtilityFilter(action: Actions.ChooseUtilityFilter): void {
        this.parts?.utilities.accept(action.draft);
    }

    // #endregion

    // #region Actions - Unexpected Replies

    private neverOffered(action: Actions.MenuReply): never {
        throw new Error(`The core does not offer ${action.$kind} in a desktop menu.`);
    }

    // #endregion
}
