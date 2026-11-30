import {
    AdoptDeviceAppearance,
    AdoptLegacySession,
    AdoptSetupCompletion,
    type AppConfiguration,
    CatchUp,
    type Change,
    CloseWindow,
    DevicePlatform,
    EngineCapability,
    EngineKind,
    FilterListsChanged,
    GetFilterLists,
    GetSiteContentBlocking,
    LaunchEnvironmentStatics,
    LaunchPlan,
    type LaunchWindowPlan,
    LaunchWindows,
    LookTiles,
    OpenWindow,
    OpenWorkspace,
    ReleasePage,
    RememberWindowsForLaunch,
    RestoreSearchCatalog,
    type SetupEntry,
    ShowStartPage,
    SiteContentBlockingChanged,
    StartupBehavior,
    WindowChromeLabel,
    WorkspaceKind,
} from "@crest/contracts";
import {
    CoreRejection,
    CrestCore,
    DevSocketTransport,
    type EngineBindingHandler,
    type RegisteredEngine,
    ShellTransport,
} from "@crest/core-client";

import { LegacyAppearance } from "./appearance/LegacyAppearance";
import { WindowAppearance } from "./appearance/WindowAppearance.svelte";
import { ComparisonGuests } from "./comparison/ComparisonGuests";
import { AnswerRefreshCheck } from "./core/AnswerRefreshCheck";
import { HeldAnswer } from "./core/HeldAnswer.svelte";
import { OpenedWorkspace } from "./core/OpenedWorkspace";
import { AnswerDelay } from "./dev-engine/AnswerDelay";
import { DevelopmentWorkspace } from "./dev-engine/DevelopmentWorkspace";
import { DevEngine } from "./dev-engine/DevEngine";
import type { ExtensionSnapshotFixture } from "./dev-engine/ExtensionSnapshotFixture";
import { FilterListUpdater } from "./FilterListUpdater";
import { PracticeSession } from "./guide/PracticeSession.svelte";
import { LaunchSessionRejection } from "./LaunchSessionRejection";
import { SettingsDestinations } from "./settings/SettingsDestinations";
import { FaviconColorReader } from "./shell/Sidebar/FaviconColorReader";
import { touchpadPhases } from "./spaces/space-pager";
import { SpacePaints } from "./spaces/SpacePaints.svelte";
import { softwareUpdates } from "./updates/SoftwareUpdates.svelte";

// #region Types

/** What a question to the core goes through: the core, and in Crest's Chromium the shell that hosts it. */
export interface CoreConnection {
    readonly core: CrestCore;
    /** Crest's Chromium, which embeds each page's own surface. */
    readonly shell: ShellTransport | null;
}

/** What a window is opened over. */
export interface Session extends CoreConnection {
    /** The device platform this host runs on, carrying platform capability facts from the core. */
    readonly platform: DevicePlatform;
    /** This device's appearance, kept current from the core's `DeviceAppearanceChanged`. */
    readonly appearance: WindowAppearance;
    /** Cached favicon and site-theme colors answered by the core for pinned tiles. */
    readonly faviconColors: FaviconColorReader;
    /** The paint each Space wears as this window draws it, dimmed or its own. */
    readonly paints: SpacePaints;
    readonly workspaceId: string;
    readonly windowId: string;
    /** The development engine's frames, outside Crest's Chromium. */
    readonly engine: DevEngine | null;
    readonly guests: ComparisonGuests | null;
    /** Set once the window is closing, when it opens no more pages. */
    readonly closing: { current: boolean };
    /** The launch this window holds back for first-run Setup, until Setup finishes and opens it. */
    readonly setup: { current: HeldLaunch | null };
    /** The pages of Settings this device offers, held for the session from before the window first paints. */
    readonly settingsCatalog: SettingsDestinations;
    /** What every house and palette tile draws, held for the session from before the window first paints. */
    readonly lookTiles: HeldAnswer<LookTiles>;
}

/** A launch held for Setup: the setup it opens, and the windows it opens once Setup finishes. */
export interface HeldLaunch {
    readonly entry: SetupEntry;
    readonly plan: LaunchWindowPlan;
}

// #endregion

/**
 * Starts the core and opens this window onto a workspace. Inside Crest's
 * Chromium the shell hosts the core and Chromium's binding is the engine;
 * in an ordinary browser the development bridge hosts the core and frames
 * stand in for the engine.
 */
export class BrowserBoot {
    // #region Static Variables

    /** The build and address of the isolated comparison host. */
    private static readonly comparisonMode: string = "comparison";
    /** The comparison host’s internal URL scheme. */
    private static readonly comparisonProtocol: string = "chrome:";
    /** The comparison host’s internal URL host. */
    private static readonly comparisonHost: string = "crest-comparison";

    /** The empty-session refusal, which has no structural fields or generated visitor. */
    private static readonly noStoredSession = new LaunchSessionRejection();

    /** What Chromium does in Crest, as the Mac registers it, less what Windows cannot back yet. */
    private static readonly chromiumCapabilities = [
        EngineCapability.pages,
        EngineCapability.navigation,
        EngineCapability.find,
        EngineCapability.zoom,
        EngineCapability.interactionState,
        EngineCapability.pageResidency,
        EngineCapability.workspaceProfiles,
        EngineCapability.workspaceTransfer,
        EngineCapability.profileDeletion,
        EngineCapability.beforeUnload,
        EngineCapability.downloads,
        EngineCapability.permissions,
        EngineCapability.viewportCapture,
        EngineCapability.inspector,
        EngineCapability.internalPages,
        EngineCapability.fullPageCapture,
        EngineCapability.pdf,
        EngineCapability.webArchive,
        EngineCapability.print,
        EngineCapability.localFiles,
        EngineCapability.extensions,
        EngineCapability.popups,
        EngineCapability.featureFlags,
        EngineCapability.audioSpectrum,
        EngineCapability.contentBlocking,
    ];

    // #endregion

    // #region Variables

    /** The development bridge named by the page. */
    private readonly bridgeUrl: string;

    /** The interface runs on Windows, whose keys and rules the core keeps apart from the Mac's. */
    private readonly configuration: AppConfiguration = {
        storageDirectory: null,
        platform: DevicePlatform.windows,
        importNames: null,
        languages: [navigator.language],
        filterResourcesUrl: null,
    };

    /** Whether this interface was built for the comparison host. */
    private get isComparisonBuild(): boolean {
        return import.meta.env.MODE === BrowserBoot.comparisonMode;
    }

    // #endregion

    // #region Constructors

    /** Prepares the window to start over the native shell or the development bridge. */
    public constructor(bridgeUrl: string) {
        this.bridgeUrl = bridgeUrl;
    }

    // #endregion

    // #region Actions - Starting

    /** Opens the core, the workspace, and the window’s first presentation. */
    public async start(): Promise<Session> {
        const guests =
            this.isComparisonBuild &&
            location.protocol === BrowserBoot.comparisonProtocol &&
            location.host === BrowserBoot.comparisonHost
                ? new ComparisonGuests()
                : null;
        const shell = !guests && ShellTransport.available() ? new ShellTransport() : null;
        let core: CrestCore;
        let bridge: DevSocketTransport | null = null;
        let engine: DevEngine | null = null;
        let registeredEngine: RegisteredEngine | null = null;
        let development: DevelopmentWorkspace | null = null;
        let windowId: string;
        let workspaceKind = WorkspaceKind.practice;
        let launches = false;
        if (shell) {
            const hello = await shell.hello();
            windowId = hello.window.toLowerCase();
            launches = hello.launch ?? false;
            // A touchpad's swipes between Spaces follow its own phases where the engine sends them.
            if (hello.wheelPhases) {
                touchpadPhases.available = true;
                shell.onWheel = (wheel) => touchpadPhases.emit(wheel);
            }
            // The core keeps the session in the engine's own profile folder, apart
            // from Chromium's profiles.
            core = await CrestCore.start(shell, {
                ...this.configuration,
                storageDirectory: `${hello.userData}\\Crest`,
            });
            await core.registerNativeEngine({
                kind: EngineKind.chromium,
                capabilities: BrowserBoot.chromiumCapabilities,
                isDefault: true,
            });
            workspaceKind = WorkspaceKind.persistent;
        } else {
            windowId = crypto.randomUUID();
            bridge = new DevSocketTransport(this.bridgeUrl);
            let binding: EngineBindingHandler = guests ?? (engine = new DevEngine());
            const address = new URLSearchParams(location.search);
            development = engine && DevelopmentWorkspace.chosenBy(address);
            if (engine && address.has("peekSnapshotFixture")) {
                const { PeekSnapshotFixture } = await import("./dev-engine/PeekSnapshotFixture");
                engine.peekSnapshot = PeekSnapshotFixture.install();
            }
            if (engine && address.has("shortcutSnapshotFixture")) {
                const { ShortcutSnapshotFixture } = await import("./dev-engine/ShortcutSnapshotFixture");
                engine.shortcutSnapshot = ShortcutSnapshotFixture.install();
            }
            // Only the snapshot harness loads the stand-in that raises engine prompts.
            if (engine && address.has("promptSnapshotFixture")) {
                const { PromptSnapshotFixture } = await import("./dev-engine/PromptSnapshotFixture");
                binding = PromptSnapshotFixture.install(engine);
                if (address.has("promptSnapshotPrivate")) {
                    development = null;
                    workspaceKind = WorkspaceKind.private;
                }
            }
            // Only the snapshot harness loads the website data a Space's Privacy lists.
            if (engine && address.has("websiteDataSnapshotFixture")) {
                const { WebsiteDataSnapshotFixture } = await import("./dev-engine/WebsiteDataSnapshotFixture");
                engine.websiteDataSnapshot = WebsiteDataSnapshotFixture.install();
            }
            if (engine && address.has("siteControlsSnapshotFixture")) {
                const { SiteControlsSnapshotFixture } = await import("./dev-engine/SiteControlsSnapshotFixture");
                engine.siteControlsSnapshot = new SiteControlsSnapshotFixture(engine);
            }
            let extensionSnapshot: ExtensionSnapshotFixture | undefined;
            if (engine && address.has("extensionSnapshotFixture")) {
                const { ExtensionSnapshotFixture } = await import("./dev-engine/ExtensionSnapshotFixture");
                extensionSnapshot = new ExtensionSnapshotFixture(engine, address);
                binding = extensionSnapshot;
            }
            // Only the snapshot harness loads the stand-in for the shell's readings.
            if (engine && address.has("shellSnapshotFixture")) {
                const { ShellSnapshotFixture } = await import("./dev-engine/ShellSnapshotFixture");
                ShellSnapshotFixture.install(engine);
            }
            // The development engine answers what the interface asks its pages
            // directly, opens the workspace the address asks for, and holds back
            // what the core sends by the delay the address asks for; the
            // comparison's guests do none of these.
            const delay = AnswerDelay.chosenBy(address);
            const transport = engine?.carrying(bridge, delay) ?? bridge;
            core = await CrestCore.start(extensionSnapshot?.carrying(transport) ?? transport, this.configuration);
            registeredEngine = await core.registerEngine(
                {
                    kind: EngineKind.chromium,
                    capabilities: [
                        ...(engine?.capabilities ?? []),
                        EngineCapability.pages,
                        EngineCapability.navigation,
                        EngineCapability.workspaceProfiles,
                        EngineCapability.profileDeletion,
                        EngineCapability.contentBlocking,
                    ],
                    isDefault: true,
                },
                binding,
            );
        }
        const { changes: opened, created } = await (development?.open(core) ?? this.openWorkspace(core, workspaceKind));
        const workspace = new OpenedWorkspace().firstIn(opened);
        if (!workspace) throw new Error(WindowChromeLabel.workspaceNotOpened.text);
        // Only a session this launch had to create meets first-run Setup: Windows
        // had no Setup before, so a session it already kept counts as set up. The
        // core adopts this once for the device, and keeps what Setup decides after.
        if (shell && launches) await core.send(AdoptSetupCompletion({ completed: !created }));
        // Carry any legacy desktop appearance keys once and receive the device's appearance from the core.
        await core.send(AdoptDeviceAppearance({ legacy: new LegacyAppearance(localStorage).read() }));
        const appearance = new WindowAppearance(core);
        const faviconColors = new FaviconColorReader(core);
        // A launch restores the search catalog for the person's language and
        // region once the session that keeps the device's preferences is open, as
        // the Mac's launch does before any window shows.
        if (!shell || launches) {
            const locale = new Intl.Locale(navigator.language);
            await core.send(RestoreSearchCatalog({ language: locale.language, region: locale.region ?? null }));
        }
        // Each window keeps its own read model, so one that opens after others
        // hears what it missed: the engines and shortcuts, the search catalog, the
        // downloads, and the questions still waiting.
        core.state.apply((await core.query(CatchUp())).changes);
        // Ad blocking's lists and the sites it leaves alone, which the core
        // publishes only as they change, read once as the Mac's core reads them.
        core.state.apply([
            FilterListsChanged({ lists: await core.query(GetFilterLists()) }),
            SiteContentBlockingChanged({ sites: await core.query(GetSiteContentBlocking()) }),
        ]);
        // The Settings catalog, asked now and held for the session, so nothing
        // that lists Settings' pages draws before it; awaited with the window.
        const settingsCatalog = SettingsDestinations.ask(core, shell === null);
        // The house and palette tiles the appearance editor and Setup draw, held the same way, so an
        // Appearance page is whole from its first frame.
        const lookTiles = HeldAnswer.ask(core, LookTiles(), new AnswerRefreshCheck(core, shell === null));
        const setup: { current: HeldLaunch | null } = { current: null };
        if (shell && launches) {
            const plan = await core.query(LaunchWindows({ environment: LaunchEnvironmentStatics.installed }));
            windowId = await this.adoptLaunchWindows(shell, plan);
            // First-run Setup holds the launch's windows back, as the Mac opens only
            // Setup's: this window shows Setup, and the windows open once it finishes.
            if (plan.setup) setup.current = { entry: plan.setup, plan };
            else await BrowserBoot.reopenLaunchWindows(shell, plan);
        }
        // A development window asked to start in first-run Setup is held for it as
        // the launch's window is, under the identity the core gives that window.
        const held = development ? await development.heldLaunch(core) : null;
        if (held) {
            windowId = held.plan.startupWindowId;
            setup.current = held;
        }
        if (!setup.current) {
            // Crest's own windows are saved windows, which the next launch reopens as
            // they were; a development window starts afresh.
            await core.send(
                OpenWindow({
                    windowId,
                    workspaceId: workspace.workspaceId,
                    saved: shell !== null,
                    copyingWindowId: null,
                    showingSpaceId: null,
                    showingTabs: [],
                    restoresTabs: shell !== null,
                }),
            );
            const comparison =
                !shell &&
                (import.meta.env.DEV || this.isComparisonBuild) &&
                new URLSearchParams(location.search).has("compare");
            if (shell && launches) await this.presentLaunchChoice(core, workspace.workspaceId, windowId);
            if (comparison) {
                const practice = core.state.workspaces.get(workspace.workspaceId);
                const first = practice?.order[0];
                if (first) PracticeSession.registerTabs(practice?.spaces.get(first));
                await this.showStartPage(core, workspace.workspaceId, windowId);
            }
        }
        const closing = { current: false };
        if (shell) {
            this.closesThroughCore(core, shell, windowId, closing, setup);
            // Crest's Chromium downloads the filter lists, as the Mac app does.
            FilterListUpdater.start(core, shell);
            // An installed Crest updates itself; the launch's window checks on schedule.
            void softwareUpdates.start(shell, core, launches);
        }
        // A snapshot session's stand-in reports an installed build, whose updates it answers.
        const standIn = engine?.shellStandIn;
        if (standIn) void softwareUpdates.start(standIn, standIn.coreForUpdates(core), false);
        // A window that dims Space colors in the dark draws its first frame with the dimmed paints in.
        const paints = new SpacePaints({ core, shell, appearance, workspaceId: workspace.workspaceId });
        await paints.whenReady();
        if (guests) bridge?.comparisonReady();
        const address = new URLSearchParams(location.search);
        const snapshotShell =
            engine && address.has("windowSnapshotShell")
                ? (await import("./dev-engine/WindowSnapshotShell")).WindowSnapshotShell.install()
                : null;
        const session: Session = {
            core,
            platform: this.configuration.platform,
            appearance,
            faviconColors,
            paints,
            engine,
            guests,
            get shell(): ShellTransport | null {
                return shell ?? (setup.current ? null : (snapshotShell?.transport ?? null));
            },
            workspaceId: workspace.workspaceId,
            windowId,
            closing,
            setup,
            settingsCatalog: await settingsCatalog,
            lookTiles: await lookTiles,
        };
        if (engine && address.has("sessionSnapshotFixture")) {
            const { SessionSnapshotFixture } = await import("./dev-engine/SessionSnapshotFixture");
            SessionSnapshotFixture.install(session);
        }
        if (engine && registeredEngine && address.has("enginePageSnapshotFixture")) {
            const { EnginePageSnapshotFixture } = await import("./dev-engine/EnginePageSnapshotFixture");
            EnginePageSnapshotFixture.install(registeredEngine, session);
        }
        return session;
    }

    // #endregion

    // #region Actions - Window launch and close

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
        if (session.shell) await BrowserBoot.reopenLaunchWindows(session.shell, held.plan);
        session.setup.current = null;
    }

    /**
     * The launch's frontmost window opens as the person chose: on a Start Page,
     * which the core chooses or opens in the Space the window shows without
     * making it the tab the session remembers, or on the tab it left. Every other
     * window opens on the tab it left, as on the Mac.
     */
    private async presentLaunchChoice(core: CrestCore, workspaceId: string, windowId: string): Promise<void> {
        const plan = await core.query(
            LaunchPlan({
                workspaceId,
                platform: DevicePlatform.windows,
                environment: LaunchEnvironmentStatics.installed,
            }),
        );
        if (plan.startup === StartupBehavior.showStartPage) await this.showStartPage(core, workspaceId, windowId);
    }

    /** Opens the window’s Start Page if the core permits it. */
    private async showStartPage(core: CrestCore, workspaceId: string, windowId: string): Promise<void> {
        const spaceId = core.state.windows.get(windowId)?.shownSpaceId;
        if (!spaceId) return;
        await core
            .send(
                ShowStartPage({
                    workspaceId,
                    windowId,
                    spaceId,
                    tabId: crypto.randomUUID(),
                    outsideSplits: false,
                    placesAsNewTab: false,
                }),
            )
            .catch((error: unknown) => {
                if (!(error instanceof CoreRejection)) throw error;
            });
    }

    /**
     * This window takes the identity the core saved the launch's frontmost
     * window by. Answers that identity.
     */
    private async adoptLaunchWindows(shell: ShellTransport, plan: LaunchWindowPlan): Promise<string> {
        await shell.adoptWindow(plan.startupWindowId);
        return plan.startupWindowId;
    }

    /** Brings back the other windows the last launch left open, behind this one, each under the identity the core saved it by. */
    private static async reopenLaunchWindows(shell: ShellTransport, plan: LaunchWindowPlan): Promise<void> {
        for (const id of plan.windowIds) {
            if (id !== plan.startupWindowId) await shell.reopenWindow(id);
        }
    }

    /**
     * However this window is asked to close, the core hears first. The window's
     * pages go for good, as a closing Mac window lets its tabs' pages go, so the
     * engine never closes them by itself, which would close their tabs. Then the
     * last window remembers every saved window for the next launch, as quitting
     * the Mac app does, and any other window closes for good. The window goes
     * either way.
     */
    private closesThroughCore(
        core: CrestCore,
        shell: ShellTransport,
        windowId: string,
        closing: { current: boolean },
        setup: { current: HeldLaunch | null },
    ): void {
        shell.onCloseRequested = (last, stack, pages) => {
            closing.current = true;
            // A window still showing Setup has opened nothing for the core to close;
            // the unfinished draft starts over at the next launch, as on the Mac.
            if (setup.current) {
                void shell.window("close");
                return;
            }
            void this.releaseWindow(core, windowId, last, stack, pages)
                .catch(() => undefined)
                .finally(() => void shell.window("close"));
        };
    }

    /** Releases the closing window’s pages and tells the core what to remember for the next launch. */
    private async releaseWindow(
        core: CrestCore,
        windowId: string,
        last: boolean,
        stack: readonly string[],
        pages: readonly string[],
    ): Promise<void> {
        for (const pageId of pages) await core.send(ReleasePage({ pageId: pageId.toLowerCase(), keepsState: false }));
        await core.send(
            last
                ? RememberWindowsForLaunch({ windowIds: stack.map((id) => id.toLowerCase()) })
                : CloseWindow({ windowId }),
        );
    }

    // #endregion

    // #region Actions - Workspaces

    /**
     * Opens the workspace a window shows. The session the core keeps in its file
     * opens as it was saved; a file that holds none yet, on a first launch, first
     * takes the session a first install starts with, as the Mac's first launch
     * does when it has no earlier release to carry over. Says whether it had to.
     */
    private async openWorkspace(
        core: CrestCore,
        kind: WorkspaceKind,
    ): Promise<{ changes: readonly Change[]; created: boolean }> {
        try {
            return { changes: await core.send(OpenWorkspace({ kind, seed: null })), created: false };
        } catch (error) {
            if (!(error instanceof CoreRejection) || !BrowserBoot.noStoredSession.respond(error.rejection)) throw error;
            await core.send(
                AdoptLegacySession({
                    installed: { core: null, wholeGraph: null, history: [], journal: null },
                    seed: null,
                }),
            );
            return { changes: await core.send(OpenWorkspace({ kind, seed: null })), created: true };
        }
    }

    // #endregion
}
