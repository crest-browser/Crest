import type * as Actions from "@crest/contracts";
import {
    BrowserCommand,
    type PlatformActionPerformer,
    SettingsDestination,
    SettingsSpaceTab,
    SetupLabel,
    SiteControlLabel,
} from "@crest/contracts";

import type { Downloads } from "../Downloads.svelte";
import type { ExtensionStore } from "../ExtensionStore";
import { SpaceBoardState } from "../library/SpaceBoard/SpaceBoardState.svelte";
import type { LocalDocuments } from "../LocalDocuments";
import type { WindowPalette } from "../palette/WindowPalette.svelte";
import type { Session } from "../Session";
import type { WindowSettings } from "../settings/WindowSettings";
import type { SetupLauncher } from "../setup/SetupLauncher.svelte";
import { SpaceAccess } from "../spaces/SpaceAccess";
import type { SpaceQuestions } from "../spaces/SpaceQuestions.svelte";
import { SoftwareUpdates } from "../updates/SoftwareUpdates.svelte";
import type { UtilityPresentation } from "../utilities/UtilityPresentation.svelte";
import type { WindowClipboard } from "../WindowClipboard";
import { WindowNotices } from "../WindowNotices";
import type { ClearUndo } from "./ClearUndo";
import { DocumentFocus } from "./DocumentFocus";
import type { PageCosmetics } from "./ElementBlocking/PageCosmetics.svelte";
import type { WindowExtensionPanels } from "./ExtensionActions/WindowExtensionPanels.svelte";
import type { HostWindow } from "./HostWindow";
import type { LayoutEditorState } from "./Layout/Editor/LayoutEditorState.svelte";
import type { WindowSidebar } from "./Sidebar/WindowSidebar.svelte";
import type { SiteControlsPopover } from "./SiteControl/SiteControlsPopover.svelte";
import { StandardMenuWork } from "./StandardMenuWork";
import { PageTabSharing } from "./TabStatus/PageTabSharing.svelte";
import type { WindowChromeLayout } from "./WindowChromeLayout.svelte";
import type { WindowContents } from "./WindowContents.svelte";
import type { WindowEditing } from "./WindowEditing";
import type { WindowFindPages } from "./WindowFindPages.svelte";
import type { WindowGuide } from "./WindowGuide";
import { WindowPageActions, type WindowPageParts } from "./WindowPageActions";
import type { WindowPeek } from "./WindowPeek.svelte";

// #region Types

/** The parts of a window that perform what the core asks of it. */
export interface WindowParts extends WindowPageParts {
    readonly window: HostWindow;
    readonly contents: WindowContents;
    readonly finds: WindowFindPages;
    readonly sidebar: WindowSidebar;
    readonly palette: WindowPalette;
    readonly utilities: UtilityPresentation;
    readonly settings: WindowSettings;
    readonly setup: SetupLauncher;
    readonly spaces: SpaceQuestions;
    readonly peek: WindowPeek;
    readonly downloads: Downloads;
    readonly extensions: ExtensionStore;
    readonly extensionPanels: WindowExtensionPanels;
    readonly clipboard: WindowClipboard;
    readonly clearUndo: ClearUndo;
    readonly files: LocalDocuments;
    readonly siteControls: SiteControlsPopover;
    readonly cosmetics: PageCosmetics;
    readonly editing: WindowEditing;
    readonly guide: WindowGuide;
    readonly layoutEditor: LayoutEditorState;
    readonly layout: WindowChromeLayout;
}

// #endregion

/**
 * Performs what the core asks of a desktop window (`PlatformAction`), as the
 * Mac's `BrowserCommandActions` performs it: each action goes to the part of
 * the window that does the work. An action the core never offers on Windows
 * says so if it ever arrives.
 */
export class WindowActionPerformer extends WindowPageActions implements PlatformActionPerformer {
    // #region Variables

    private readonly parts: WindowParts;
    private readonly session: Session;

    /** The sidebar a row's rename starts in: the Space manager's cards while it shows, else the window's. */
    private get renamingSidebar(): WindowSidebar {
        const board = SpaceBoardState.of(this.session);
        return (board?.isPresented && board.sidebar) || this.parts.sidebar;
    }

    // #endregion

    // #region Constructors

    public constructor(parts: WindowParts) {
        super(parts.clipboard, parts);
        const { session } = parts;
        this.parts = parts;
        this.session = session;
        $effect(() => session.core.state.platformActions.attach(session.windowId, this, new DocumentFocus()));
    }

    // #endregion

    // #region Actions - Windows and Chrome

    public openNormalWindow(_action: Actions.OpenNormalWindow): void {
        this.parts.window.openNew();
    }

    public openBlankWindow(action: Actions.OpenBlankWindow): void {
        this.parts.window.openBlank(action.spaceId);
    }

    /** A Quick Window over this window, in the Space the core names or the one the window shows. */
    public openQuickWindow(action: Actions.OpenQuickWindow): void {
        const spaceId = action.spaceId ?? this.parts.contents.space?.id;
        if (spaceId) void this.parts.window.openQuick(spaceId, action.initialUrl);
    }

    public openPrivateWindow(action: Actions.OpenPrivateWindow): void {
        this.parts.window.openPrivate(action.initialUrl);
    }

    public closeHostWindow(_action: Actions.CloseHostWindow): void {
        this.parts.window.requestClose();
    }

    public dismissPalette(_action: Actions.DismissPalette): void {
        this.parts.palette.dismiss();
    }

    public closePeek(_action: Actions.ClosePeek): void {
        this.parts.peek.closeFromKeyboard();
    }

    public openNewTabPalette(_action: Actions.OpenNewTabPalette): void {
        this.parts.palette.toggleNewTab();
    }

    public openLocationPalette(action: Actions.OpenLocationPalette): void {
        this.parts.palette.editLocation(action.initialAddress);
    }

    public toggleSidebar(_action: Actions.ToggleSidebar): void {
        this.parts.sidebar.togglePresentation();
    }

    public presentLayoutEditor(_action: Actions.PresentLayoutEditor): void {
        this.parts.layoutEditor.toggle();
    }

    public togglePageOnly(_action: Actions.TogglePageOnly): void {
        this.parts.layout.togglePageOnly();
    }

    public toggleLibrary(_action: Actions.ToggleLibrary): void {
        this.parts.utilities.toggleLibrary();
    }

    public presentSiteControls(action: Actions.PresentSiteControls): void {
        this.parts.siteControls.present(action.pageId);
    }

    public presentExtensions(action: Actions.PresentExtensions): void {
        this.parts.siteControls.present(action.pageId, {
            button: BrowserCommand.listExtensions,
            destination: SiteControlLabel.extensions,
        });
    }

    public toggleUtility(action: Actions.ToggleUtility): void {
        this.parts.utilities.toggle(action.surface);
    }

    public presentUtility(action: Actions.PresentUtility): void {
        this.parts.utilities.present(action.surface);
    }

    public chooseUtilityFilter(action: Actions.ChooseUtilityFilter): void {
        if (action.website) return this.parts.utilities.filterWebsite(action.surface, action.spaceId, action.website);
        this.parts.utilities.chooseFilter(action.surface, action.filter);
    }

    public openSettings(_action: Actions.OpenSettings): void {
        this.parts.settings.open();
    }

    /** Edit Space…: the Space's settings beside its card in the Space manager, as the Mac's `presentSpaceSettings`. */
    public openSpaceAppearance(action: Actions.OpenSpaceAppearance): void {
        if (!this.editInSpaceManager(action.spaceId, false)) this.parts.settings.openSpaceAppearance(action.spaceId);
    }

    public openLocalFile(_action: Actions.OpenLocalFile): void {
        void this.parts.files.choose().catch(() => WindowNotices.shared.postFailure(SetupLabel.unexplained.text));
    }

    /** A row of the standard menus the window's application menu holds, as AppKit performs the Mac's. */
    public performStandardMenuAction(action: Actions.PerformStandardMenuAction): void {
        StandardMenuWork.of(action.action)?.perform({ editing: this.parts.editing, window: this.parts.window });
    }

    // #endregion

    // #region Actions - App and Space Services

    public showPasswords(action: Actions.ShowPasswords): void {
        this.parts.settings.openPasswords(action.spaceId);
    }

    public closePrivateBrowsing(action: Actions.ClosePrivateBrowsing): void {
        this.neverOffered(action);
    }

    public tidyOpenTabs(action: Actions.TidyOpenTabs): void {
        this.neverOffered(action);
    }

    public showArtworkCredits(_action: Actions.ShowArtworkCredits): void {
        this.parts.spaces.showCredits();
    }

    /** Windows shows Crest's version, its updates and where to get help on the About page of Settings. */
    public showAbout(_action: Actions.ShowAbout): void {
        this.parts.settings.openPage(SettingsDestination.about);
    }

    /** Checks for an update where About shows how the check goes, as the Mac's updater shows its own. */
    public checkForUpdates(_action: Actions.CheckForUpdates): void {
        this.parts.settings.openPage(SettingsDestination.about);
        void SoftwareUpdates.shared.check();
    }

    public openGettingStarted(_action: Actions.OpenGettingStarted): void {
        this.parts.guide.open();
    }

    public offerClearUndo(action: Actions.OfferClearUndo): void {
        this.parts.clearUndo.offer(action.spaceId, action.clearId, action.message);
    }

    // #endregion

    // #region Actions - Page and Engine

    public presentFindInPage(action: Actions.PresentFindInPage): void {
        if (!this.parts.utilities.focusSearch() && action.pageId) this.parts.finds.present(action.pageId);
    }

    public findNextInPage(action: Actions.FindNextInPage): void {
        if (action.pageId) this.parts.finds.findAgain(action.pageId, false);
    }

    public findPreviousInPage(action: Actions.FindPreviousInPage): void {
        if (action.pageId) this.parts.finds.findAgain(action.pageId, true);
    }

    public startElementBlocking(action: Actions.StartElementBlocking): void {
        this.parts.cosmetics.pick(action.pageId, action.fromContextMenu);
    }

    public toggleTranslationToolbar(action: Actions.ToggleTranslationToolbar): void {
        this.neverOffered(action);
    }

    public translateHostPage(action: Actions.TranslateHostPage): void {
        this.neverOffered(action);
    }

    public showPageQrCode(action: Actions.ShowPageQrCode): void {
        this.parts.siteControls.present(action.pageId, { link: action.link });
    }

    public addPageToHomeScreen(action: Actions.AddPageToHomeScreen): void {
        this.neverOffered(action);
    }

    public hideCompactToolbar(action: Actions.HideCompactToolbar): void {
        this.neverOffered(action);
    }

    public stopHostTabSharing(action: Actions.StopHostTabSharing): void {
        PageTabSharing.shared.stopTab(this.session, action.tabId);
    }

    public returnHostTabToSavedAddress(action: Actions.ReturnHostTabToSavedAddress): void {
        this.neverOffered(action);
    }

    public reloadHostTab(action: Actions.ReloadHostTab): void {
        this.neverOffered(action);
    }

    // #endregion

    // #region Actions - Inline Renaming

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

    /**
     * Windows names a Space on its own page of Settings, which opens with its
     * name ready to edit: beside its card in the Space manager, where the
     * platform has one, as the Mac's new Space opens there.
     */
    public beginSpaceRename(action: Actions.BeginSpaceRename): void {
        if (!this.editInSpaceManager(action.spaceId, true)) {
            this.parts.settings.renameSpace(action.spaceId, action.opensAppearance);
        }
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

    // #endregion

    // #region Actions - Pickers

    public pickTabIcon(action: Actions.PickTabIcon): void {
        this.parts.sidebar.chooseTabIcon(action.spaceId, action.tabId);
    }

    public pickFolderIcon(action: Actions.PickFolderIcon): void {
        this.parts.sidebar.chooseFolderLook(action.spaceId, action.folderId, false);
    }

    public pickFolderColor(action: Actions.PickFolderColor): void {
        this.parts.sidebar.chooseFolderLook(action.spaceId, action.folderId, true);
    }

    public pickSplitGroupIcon(action: Actions.PickSplitGroupIcon): void {
        this.parts.sidebar.chooseSplitLook(action.spaceId, action.groupId, false);
    }

    public pickSplitGroupColor(action: Actions.PickSplitGroupColor): void {
        this.parts.sidebar.chooseSplitLook(action.spaceId, action.groupId, true);
    }

    // #endregion

    // #region Actions - Confirmations

    public confirmDeleteFolder(action: Actions.ConfirmDeleteFolder): void {
        this.parts.sidebar.confirmDeleteFolder(action.spaceId, action.folderId);
    }

    public confirmSeparateSpace(action: Actions.ConfirmSeparateSpace): void {
        this.parts.spaces.confirmSeparation(action);
    }

    public confirmJoinSpaceGroup(action: Actions.ConfirmJoinSpaceGroup): void {
        this.parts.spaces.confirmJoin(action);
    }

    public confirmDeleteSpace(action: Actions.ConfirmDeleteSpace): void {
        this.parts.spaces.confirmDeletion(action);
    }

    public confirmDeleteSpaceWithSubSpaces(action: Actions.ConfirmDeleteSpaceWithSubSpaces): void {
        this.parts.spaces.confirmGroupDeletion(action);
    }

    /** Verifies the device owner before the Space receives its protection. */
    public verifySpaceProtection(action: Actions.VerifySpaceProtection): void {
        void SpaceAccess.shared.protectSpace(this.session, action);
    }

    public beginSpaceLockRemoval(action: Actions.BeginSpaceLockRemoval): void {
        this.parts.spaces.removeLock(action);
    }

    // #endregion

    // #region Actions - Sidebar Selection

    public selectAllSidebarItems(action: Actions.SelectAllSidebarItems): void {
        this.parts.sidebar.selectAll(action.spaceId, action.sections);
    }

    public clearSidebarSelection(action: Actions.ClearSidebarSelection): void {
        this.parts.sidebar.clearSelection(action.spaceId, action.expectedRevision);
    }

    public closeSidebarSelection(_action: Actions.CloseSidebarSelection): void {
        this.parts.sidebar.input?.closeSelection();
    }

    public revealSidebarTab(action: Actions.RevealSidebarTab): void {
        void this.parts.sidebar.revealTab(action.spaceId, action.tabId);
    }

    /** RestoreSyncedTabs shows the tab and the core opens its page on this platform. */
    public showRestoredTab(action: Actions.ShowRestoredTab): void {
        this.neverOffered(action);
    }

    public showSpaceForShortcut(_action: Actions.ShowSpaceForShortcut): void {
        this.parts.sidebar.revealForSpaceShortcut();
    }

    /** Only a sidebar menu surface that picks by tapping asks for this. */
    public beginSidebarPicking(action: Actions.BeginSidebarPicking): void {
        this.neverOffered(action);
    }

    public addTabToSidebarSelection(action: Actions.AddTabToSidebarSelection): void {
        this.parts.sidebar.addTabToSelection(action.spaceId, action.tabId);
    }

    public addFolderToSidebarSelection(action: Actions.AddFolderToSidebarSelection): void {
        this.parts.sidebar.addFolderToSelection(action.spaceId, action.folderId);
    }

    public reselectSidebarItems(action: Actions.ReselectSidebarItems): void {
        this.parts.sidebar.reselect(action.spaceId, action.tabIds, action.folderIds, action.expectedRevision);
    }

    // #endregion

    // #region Actions - Downloads, Peek and Extensions

    public announceFinishedDownload(action: Actions.AnnounceFinishedDownload): void {
        this.parts.downloads.announceFinished(action.downloadId, action.offersOpen);
    }

    public openDownloadFile(action: Actions.OpenDownloadFile): void {
        this.parts.downloads.openFile(action.downloadId);
    }

    public revealDownloadInFolder(action: Actions.RevealDownloadInFolder): void {
        this.parts.downloads.revealFile(action.downloadId);
    }

    public showDownloadPreview(action: Actions.ShowDownloadPreview): void {
        this.neverOffered(action);
    }

    public beginDownloadShare(action: Actions.BeginDownloadShare): void {
        this.parts.downloads.shareFile(action.downloadId);
    }

    public beginDownloadSaveToFiles(action: Actions.BeginDownloadSaveToFiles): void {
        this.neverOffered(action);
    }

    public promotePeekToSpace(action: Actions.PromotePeekToSpace): void {
        void this.parts.peek.promote(action.spaceId);
    }

    public openLinkInPeek(action: Actions.OpenLinkInPeek): void {
        this.parts.peek.openLink(action.pageId, action.url);
    }

    public confirmRemoveExtension(action: Actions.ConfirmRemoveExtension): void {
        this.parts.extensions.askRemoval(this.session, action.spaceId, action.extensionId);
    }

    public refreshExtensionActions(_action: Actions.RefreshExtensionActions): void {
        this.parts.extensions.changedHere();
    }

    public openExtensionSidePanel(action: Actions.OpenExtensionSidePanel): void {
        this.parts.extensionPanels.open(action);
    }

    public closeExtensionSidePanel(action: Actions.CloseExtensionSidePanel): void {
        this.parts.extensionPanels.closeFromMenu(action);
    }

    // #endregion

    // #region Actions - Settings

    public presentSamplePeek(_action: Actions.PresentSamplePeek): void {
        this.parts.peek.presentSample();
    }

    public openWebLink(action: Actions.OpenWebLink): void {
        this.parts.browsing.openLink(action.url);
    }

    public presentSetup(action: Actions.PresentSetup): void {
        if (this.session.readyCatalogs) {
            this.parts.setup.open(action.entry);
            return;
        }
        void this.session.catalogs.then(
            () => this.parts.setup.open(action.entry),
            () => undefined,
        );
    }

    // #endregion

    // #region Actions - Unavailable

    /** An action the core never offers on Windows, which arriving means a rule changed underneath the window. */
    private neverOffered(action: Actions.PlatformAction): never {
        throw new Error(`The core never offers ${action.$kind} on Windows, yet asked this window to perform it.`);
    }

    // #endregion
}
