import {
    AdoptDeviceAppearance,
    type AppConfiguration,
    CatchUp,
    DevicePlatform,
    FilterListsChanged,
    GetFilterLists,
    GetSiteContentBlocking,
    LookTiles,
    NativeView,
    OpenWindow,
    RestoreSearchCatalog,
    SiteContentBlockingChanged,
    WindowChromeLabel,
} from "@crest/contracts";
import { ShellTransport } from "@crest/core-client";

import { LegacyAppearance } from "./appearance/LegacyAppearance";
import { WindowAppearance } from "./appearance/WindowAppearance.svelte";
import type { BootHost } from "./BootHost";
import { AnswerRefreshCheck } from "./core/AnswerRefreshCheck";
import { HeldAnswer } from "./core/HeldAnswer.svelte";
import { OpenedWorkspace } from "./core/OpenedWorkspace";
import { type HeldLaunch, Session } from "./Session";
import { SettingsDestinations } from "./settings/SettingsDestinations";
import { FaviconColorReader } from "./shell/Sidebar/FaviconColorReader";
import { ShellBootHost } from "./ShellBootHost";
import { SpacePaints } from "./spaces/SpacePaints.svelte";

/**
 * Starts the core and opens this window onto a workspace, in the host the
 * document is in (`BootHost`): Crest's Chromium in the product, and in a
 * development or comparison build an ordinary browser or the comparison host
 * as well.
 */
export class BrowserBoot {
    // #region Variables

    /** The interface runs on Windows, whose keys and rules the core keeps apart from the Mac's. */
    private readonly configuration: AppConfiguration = {
        storageDirectory: null,
        platform: DevicePlatform.windows,
        importNames: null,
        languages: [navigator.language],
        filterResourcesUrl: null,
    };

    // #endregion

    // #region Actions - Starting

    /** Opens the core, the workspace, and the window’s first presentation. */
    public async start(): Promise<Session | null> {
        const host = await this.connect();
        try {
            return await this.open(host);
        } catch (error) {
            await host.failed(error);
            throw error;
        }
    }

    /**
     * The host this document is in. A product build runs only inside Crest's
     * Chromium, so its bundle leaves the other hosts and their engines out.
     */
    private async connect(): Promise<BootHost> {
        if (!__CREST_PRODUCT__) {
            const { ComparisonBootHost } = await import("./comparison/ComparisonBootHost");
            if (ComparisonBootHost.isHere) return new ComparisonBootHost();
            const { DevelopmentBootHost } = await import("./dev-engine/DevelopmentBootHost");
            if (!ShellTransport.available()) return new DevelopmentBootHost();
        }
        return ShellBootHost.connect();
    }

    private async open(host: BootHost): Promise<Session | null> {
        const { shell, role } = host;
        const core = await host.startCore(this.configuration);
        const workspace = new OpenedWorkspace().firstIn(await host.openWorkspace(core));
        if (!workspace) throw new Error(WindowChromeLabel.workspaceNotOpened.text);
        await host.workspaceOpened(core);
        // Carry any legacy desktop appearance keys once and receive the device's appearance from the core.
        await core.send(AdoptDeviceAppearance({ legacy: new LegacyAppearance(localStorage).read() }));
        const appearance = new WindowAppearance(core);
        const faviconColors = new FaviconColorReader(core);
        // A launch restores the search catalog for the person's language and
        // region once the session that keeps the device's preferences is open, as
        // the Mac's launch does before any window shows.
        if (host.restoresSearchCatalog) {
            const locale = new Intl.Locale(navigator.language);
            await core.send(RestoreSearchCatalog({ language: locale.language, region: locale.region ?? null }));
        }
        // Read again after the startup intents. Apply catch-up as soon as it
        // answers so a later change can take effect while the other reads finish.
        const privateWorkspaceId = host.quick?.isPrivate ? host.quick.workspaceId : null;
        const [, lists, sites] = await Promise.all([
            core.query(CatchUp({ privateWorkspaceId })).then(({ changes }) => core.state.apply(changes)),
            core.query(GetFilterLists()),
            core.query(GetSiteContentBlocking()),
        ]);
        core.state.apply([FilterListsChanged({ lists }), SiteContentBlockingChanged({ sites })]);
        if (!(await host.presentsWindow(core, workspace.workspaceId))) return null;
        // Settings and Setup each present their catalogs whole. An ordinary
        // browsing window has no use for these answers until one of them opens.
        const settings = new SettingsDestinations(core, shell === null);
        const looks = HeldAnswer.ask(core, LookTiles(), new AnswerRefreshCheck(core, shell === null));
        const catalogs = Promise.all([settings.ready, looks]).then(([, lookTiles]) => ({ settings, looks: lookTiles }));
        // A restored surface awaits these in boot. Otherwise the mounted
        // window reports a preparation failure when it takes over the session.
        void catalogs.catch(() => undefined);
        const setup: { current: HeldLaunch | null } = { current: await host.claimLaunch(core) };
        host.requireOpenFrame();
        const workspaceId = await host.browsedWorkspace(core, workspace.workspaceId);
        if (!setup.current && role.opensCoreWindow && !role.borrowsSpace) {
            // Crest's own browser windows are saved windows, which the next launch
            // reopens as they were; the private window and a development window
            // start afresh and are never remembered.
            await core.send(
                OpenWindow({
                    windowId: host.windowId,
                    workspaceId,
                    saved: host.savesWindow,
                    copyingWindowId: null,
                    showingSpaceId: null,
                    showingTabs: [],
                    restoresTabs: host.savesWindow,
                }),
            );
            await host.windowOpened(core, workspaceId);
        }
        host.requireOpenFrame();
        host.startServices(core);
        // A window that dims Space colors in the dark draws its first frame with the dimmed paints in.
        const paints = new SpacePaints({ core, shell, appearance, workspaceId });
        await paints.whenReady();
        host.readyToPresent();
        host.requireOpenFrame();
        const session = new Session({
            core,
            installedBuild: host.installedBuild,
            platform: this.configuration.platform,
            appearance,
            faviconColors,
            paints,
            engine: host.engine,
            guests: host.guests,
            shell,
            workspaceId,
            windowId: host.windowId,
            role,
            shellWindowId: host.shellWindowId,
            quick: host.quick,
            closing: host.closing,
            setup,
            catalogs,
        });
        host.sessionMade(session);
        if (setup.current || this.restoresSettings(session)) await session.catalogs;
        return session;
    }

    private restoresSettings(session: Session): boolean {
        const { core, workspaceId, windowId } = session;
        const window = core.state.windows.get(windowId);
        if (!window) return false;
        const workspace = core.state.workspaces.get(workspaceId);
        return (
            window.cards.some((cards) =>
                workspace?.spaces
                    .get(cards.spaceId)
                    ?.tabs.some((tab) => tab.nativeView === NativeView.settings && cards.tabIds.includes(tab.id)),
            ) ||
            window.shownTabs.some((shown) =>
                workspace?.spaces
                    .get(shown.spaceId)
                    ?.tabs.some((tab) => tab.id === shown.tabId && tab.nativeView === NativeView.settings),
            )
        );
    }

    // #endregion

    // #region Actions - Held launch

    /**
     * Opens the windows a launch held for Setup once Setup has finished: this
     * window, on the Space Setup finished on, and the others behind it, as the
     * Mac opens the held launch on Setup's frame, not on the startup choice.
     */
    public static async openHeldLaunch(session: Session, showingSpaceId: string | null): Promise<void> {
        const held = session.setup.current;
        if (!held) return;
        // Crest's own window is a saved window; a development window, whose
        // workspace keeps nothing, starts afresh as it does without Setup.
        await session.core.send(
            OpenWindow({
                windowId: session.windowId,
                workspaceId: session.workspaceId,
                saved: session.shell !== null,
                copyingWindowId: null,
                showingSpaceId,
                showingTabs: [],
                restoresTabs: true,
            }),
        );
        if (session.shell) {
            await session.shell.browserReady();
            await ShellBootHost.reopenLaunchWindows(session.shell, held.plan);
        }
        session.setup.current = null;
    }

    // #endregion
}
