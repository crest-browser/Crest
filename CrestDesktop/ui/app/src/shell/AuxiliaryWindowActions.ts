import type * as Actions from "@crest/contracts";

import type { WindowClipboard } from "../WindowClipboard";

/**
 * The actions a Quick Window and Getting Started’s practice window have in
 * common. Both can copy. Neither owns a full browser window’s controls.
 * Each concrete window still implements PlatformActionPerformer so a new
 * action must have an explicit home.
 */
export abstract class AuxiliaryWindowActions {
    // #region Variables

    private readonly clipboard: WindowClipboard;

    // #endregion

    // #region Constructors

    protected constructor(clipboard: WindowClipboard) {
        this.clipboard = clipboard;
    }

    // #endregion

    // #region Abstract Methods

    /** Reports an action that the core never offers for this kind of window. */
    protected abstract neverOffered(action: Actions.PlatformAction): never;

    // #endregion

    // #region Actions - Clipboard

    public copyLinkMarkdown(action: Actions.CopyLinkMarkdown): void {
        this.clipboard.copyMarkdown(action.link);
    }

    public copyLinkUrls(action: Actions.CopyLinkUrls): void {
        this.clipboard.copyLinks(action.links);
    }

    public copyPlainText(action: Actions.CopyPlainText): void {
        this.clipboard.copyText(action.text);
    }

    // #endregion

    // #region Actions - Space Management in the Browser Window

    public verifySpaceProtection(_action: Actions.VerifySpaceProtection): void {}

    public beginSpaceLockRemoval(_action: Actions.BeginSpaceLockRemoval): void {}

    public beginSpaceRename(_action: Actions.BeginSpaceRename): void {}

    public confirmDeleteSpace(_action: Actions.ConfirmDeleteSpace): void {}

    public confirmDeleteSpaceWithSubSpaces(_action: Actions.ConfirmDeleteSpaceWithSubSpaces): void {}

    public confirmJoinSpaceGroup(_action: Actions.ConfirmJoinSpaceGroup): void {}

    public confirmSeparateSpace(_action: Actions.ConfirmSeparateSpace): void {}

    public openSpaceAppearance(_action: Actions.OpenSpaceAppearance): void {}

    public showArtworkCredits(_action: Actions.ShowArtworkCredits): void {}

    // #endregion

    // #region Actions - Browser Tabs, Layout and Navigation

    public closeSidebarSelection(_action: Actions.CloseSidebarSelection): void {}

    public revealSidebarTab(_action: Actions.RevealSidebarTab): void {}

    public showSpaceForShortcut(_action: Actions.ShowSpaceForShortcut): void {}

    public offerClearUndo(_action: Actions.OfferClearUndo): void {}

    public toggleSidebar(_action: Actions.ToggleSidebar): void {}

    public presentLayoutEditor(_action: Actions.PresentLayoutEditor): void {}

    public togglePageOnly(_action: Actions.TogglePageOnly): void {}

    public performStandardMenuAction(_action: Actions.PerformStandardMenuAction): void {}

    public openNewTabPalette(_action: Actions.OpenNewTabPalette): void {}

    public dismissPalette(_action: Actions.DismissPalette): void {}

    public openWebLink(_action: Actions.OpenWebLink): void {}

    public openLocalFile(_action: Actions.OpenLocalFile): void {}

    public openLinkInPeek(_action: Actions.OpenLinkInPeek): void {}

    public closePeek(_action: Actions.ClosePeek): void {}

    public presentSamplePeek(_action: Actions.PresentSamplePeek): void {}

    public presentSetup(_action: Actions.PresentSetup): void {}

    // #endregion

    // #region Actions - Browser Window Tools and Lists

    public findNextInPage(_action: Actions.FindNextInPage): void {}

    public findPreviousInPage(_action: Actions.FindPreviousInPage): void {}

    public presentFindInPage(_action: Actions.PresentFindInPage): void {}

    public presentSiteControls(_action: Actions.PresentSiteControls): void {}

    public presentExtensions(_action: Actions.PresentExtensions): void {}

    public refreshExtensionActions(_action: Actions.RefreshExtensionActions): void {}

    public confirmRemoveExtension(_action: Actions.ConfirmRemoveExtension): void {}

    public showPageQrCode(_action: Actions.ShowPageQrCode): void {}

    public startElementBlocking(_action: Actions.StartElementBlocking): void {}

    public toggleLibrary(_action: Actions.ToggleLibrary): void {}

    public toggleUtility(_action: Actions.ToggleUtility): void {}

    public presentUtility(_action: Actions.PresentUtility): void {}

    public chooseUtilityFilter(_action: Actions.ChooseUtilityFilter): void {}

    public announceFinishedDownload(_action: Actions.AnnounceFinishedDownload): void {}

    public openDownloadFile(_action: Actions.OpenDownloadFile): void {}

    public revealDownloadInFolder(_action: Actions.RevealDownloadInFolder): void {}

    // #endregion

    // #region Actions - Other Platforms’ Sidebar and Tab Hosts

    public beginSidebarPicking(_action: Actions.BeginSidebarPicking): void {}

    public beginSavedAddressEdit(_action: Actions.BeginSavedAddressEdit): void {}

    public showRestoredTab(_action: Actions.ShowRestoredTab): void {}

    public returnHostTabToSavedAddress(_action: Actions.ReturnHostTabToSavedAddress): void {}

    public reloadHostTab(_action: Actions.ReloadHostTab): void {}

    // #endregion

    // #region Actions - Never Offered in These Windows

    public addPageToHomeScreen(action: Actions.AddPageToHomeScreen): void {
        this.neverOffered(action);
    }

    public beginDownloadSaveToFiles(action: Actions.BeginDownloadSaveToFiles): void {
        this.neverOffered(action);
    }

    public checkForUpdates(action: Actions.CheckForUpdates): void {
        this.neverOffered(action);
    }

    public closePrivateBrowsing(action: Actions.ClosePrivateBrowsing): void {
        this.neverOffered(action);
    }

    public hideCompactToolbar(action: Actions.HideCompactToolbar): void {
        this.neverOffered(action);
    }

    public openExtensionSidePanel(action: Actions.OpenExtensionSidePanel): void {
        this.neverOffered(action);
    }

    public closeExtensionSidePanel(action: Actions.CloseExtensionSidePanel): void {
        this.neverOffered(action);
    }

    public openGettingStarted(action: Actions.OpenGettingStarted): void {
        this.neverOffered(action);
    }

    public openSettings(action: Actions.OpenSettings): void {
        this.neverOffered(action);
    }

    public showAbout(action: Actions.ShowAbout): void {
        this.neverOffered(action);
    }

    public showDownloadPreview(action: Actions.ShowDownloadPreview): void {
        this.neverOffered(action);
    }

    public showPasswords(action: Actions.ShowPasswords): void {
        this.neverOffered(action);
    }

    public stopHostTabSharing(action: Actions.StopHostTabSharing): void {
        this.neverOffered(action);
    }

    public tidyOpenTabs(action: Actions.TidyOpenTabs): void {
        this.neverOffered(action);
    }

    public toggleTranslationToolbar(action: Actions.ToggleTranslationToolbar): void {
        this.neverOffered(action);
    }

    public translateHostPage(action: Actions.TranslateHostPage): void {
        this.neverOffered(action);
    }

    // #endregion
}
