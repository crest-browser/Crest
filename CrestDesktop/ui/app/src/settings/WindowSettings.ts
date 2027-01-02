import {
    ChangeResponder,
    CloseTab,
    type NativeTabShown,
    NativeView,
    SettingsDestination as SettingsPageDestination,
    SettingsSpaceTab,
    ShowNativeTab,
    type SpaceState,
} from "@crest/contracts";

import type { Session } from "../Session";
import type { WindowContents } from "../shell/WindowContents.svelte";
import { type SettingsDestination, SettingsRequests } from "./SettingsRequests.svelte";
import { SpaceRename } from "./SpaceRename.svelte";

/**
 * A window's Settings, as the Mac's Settings presentation: a tab of a Space,
 * one to a Space. Ctrl+, shows the shown Space's Settings tab, or opens one
 * beside the shown tab; a page of Settings, or a Space's own page there, is
 * asked of the tab as it shows. Windows edits a Space's name, icon and
 * profile on its page, as the Mac's Edit Space… opens its editor, and
 * Rename edits the name there in place.
 */
export class WindowSettings extends ChangeResponder<void, string> {
    // #region Static Variables

    /** Each window's Settings, by the session it is open over: each window is its own document. */
    private static readonly windows = new WeakMap<Session, WindowSettings>();

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly contents: WindowContents;

    /** The Space whose page is asked to edit its name. */
    public readonly rename = new SpaceRename();

    // #endregion

    // #region Constructors

    public constructor(session: Session, contents: WindowContents) {
        super();
        this.session = session;
        this.contents = contents;
        WindowSettings.windows.set(session, this);
    }

    // #endregion

    // #region Actions - Lookup

    /** The Settings of the window open over `session`, once it has drawn. */
    public static of(session: Session): WindowSettings | undefined {
        return WindowSettings.windows.get(session);
    }

    // #endregion

    // #region Actions - Showing

    /** Shows the shown Space's Settings tab, or opens one. */
    public open(): void {
        const space = this.contents.space;
        if (space) this.show(space, null);
    }

    /**
     * Shows Settings on the page the palette's Settings Pages named: a page
     * whose subject a Space holds opens on the tab of the shown Space's page
     * that holds it (`SettingsSpaceTab.destination`), as the Mac's do.
     */
    public async openPage(destination: SettingsPageDestination): Promise<boolean> {
        const space = this.contents.space;
        if (!space) return false;
        return this.show(space, { destination });
    }

    /** Opens Autofill in the Space that offered its Passwords command. */
    public openPasswords(spaceId: string): void {
        if (!this.session.shell?.supportsPasswordManagement) return;
        const space = this.session.core.state.space(this.session.workspaceId, spaceId);
        if (space) this.show(space, { destination: SettingsPageDestination.passwords });
    }

    /** Opens Autofill and its protected Payment Cards panel. */
    public openPaymentCards(): void {
        if (!this.session.shell?.supportsPaymentCards) return;
        const space = this.contents.space;
        if (space) this.show(space, { destination: SettingsPageDestination.passwords }, true);
    }

    /** Leaves the page already here, or dismisses a tab opened just for the engine's manager. */
    public async replaceEngineAutofillPage(pageId: string, empty: boolean): Promise<void> {
        const page = this.session.core.state.pages.get(pageId);
        if (page?.windowId !== this.session.windowId || page.workspaceId !== this.session.workspaceId) return;
        if (empty && page.tabId) {
            await this.session.core.sendQuietly(
                CloseTab({
                    workspaceId: page.workspaceId,
                    windowId: this.session.windowId,
                    spaceId: page.spaceId,
                    tabId: page.tabId,
                    returnTabId: null,
                }),
            );
        }
        this.openPasswords(page.spaceId);
    }

    /** Shows a Space's own page of Settings on its appearance, in that Space. */
    public openSpaceAppearance(spaceId: string): void {
        const space = this.session.core.state.workspaces.get(this.session.workspaceId)?.spaces.get(spaceId);
        if (space) this.show(space, { spaceId, tab: SettingsSpaceTab.appearance });
    }

    /** Edits the name on the current Settings tab or on Appearance for a new Space. */
    public renameSpace(spaceId: string, opensAppearance: boolean): void {
        const space = this.session.core.state.workspaces.get(this.session.workspaceId)?.spaces.get(spaceId);
        if (!space) return;
        void this.show(space, opensAppearance ? { spaceId, tab: SettingsSpaceTab.appearance } : { spaceId }).then(
            (shown) => {
                if (shown) this.rename.request(spaceId);
            },
        );
    }

    /** Shows the shown Space's extensions in Settings. */
    public openExtensions(): void {
        const space = this.contents.space;
        if (space) this.show(space, { spaceId: space.id, tab: SettingsSpaceTab.extensions });
    }

    /** Route only to the tab the core actually showed, even if another window just opened it. */
    private async show(
        space: SpaceState,
        selection: SettingsDestination | null,
        opensPaymentCards = false,
    ): Promise<boolean> {
        if (!this.session.readyCatalogs && !(await this.session.catalogs.catch(() => null))) return false;
        const { windowId, core } = this.session;
        const changes = await core
            .send(
                ShowNativeTab({
                    windowId,
                    spaceId: space.id,
                    profileId: space.profileId,
                    view: NativeView.settings,
                    afterTabId: space.id === this.contents.space?.id ? this.contents.tabId : null,
                }),
            )
            .catch(() => []);
        for (const change of changes) {
            const tabId = this.respond(change);
            if (!tabId) continue;
            if (selection && "destination" in selection) {
                const path = this.session.presentedCatalogs.settings.path(selection.destination);
                selection = path.spaceTab ? { spaceId: space.id, tab: path.spaceTab } : { destination: path.page };
            }
            if (selection) SettingsRequests.shared.request(tabId, selection);
            if (opensPaymentCards && this.contents.tabId === tabId)
                await this.session.shell?.managePaymentCards().catch(() => undefined);
            return true;
        }
        return false;
    }

    public override nativeTabShown(shown: NativeTabShown): string | undefined {
        return shown.windowId === this.session.windowId && shown.view === NativeView.settings ? shown.tabId : undefined;
    }

    // #endregion
}
