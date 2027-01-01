import { createSubscriber } from "svelte/reactivity";

import {
    type DevicePlatform,
    type LaunchWindowPlan,
    type LookTiles,
    PagePhase,
    type SetupEntry,
    type WidgetLook,
} from "@crest/contracts";
import type { CoreState, ShellUpdateSettings } from "@crest/core-client";
import type { CrestCore, ShellTransport } from "@crest/core-client";

import type { WindowAppearance } from "./appearance/WindowAppearance.svelte";
import type { ComparisonGuests } from "./comparison/ComparisonGuests";
import type { HeldAnswer } from "./core/HeldAnswer.svelte";
import type { DevEngine } from "./dev-engine/DevEngine";
import type { QuickWindowRequest } from "./quick-window/QuickWindowRequest";
import type { SettingsDestinations } from "./settings/SettingsDestinations";
import { PageHistorySwipes } from "./shell/PageHistorySwipes.svelte";
import type { FaviconColorReader } from "./shell/Sidebar/FaviconColorReader";
import type { SpacePaints } from "./spaces/SpacePaints.svelte";
import type { WindowRole } from "./WindowRole";

// #region Types

/** What a question to the core goes through: the core, and in Crest's Chromium the shell that hosts it. */
export interface QueryConnection {
    readonly core: Pick<CrestCore, "query" | "prepareQuery"> & {
        readonly state?: Partial<Pick<CoreState, "subscribe">>;
    };
    readonly shell?: ShellTransport | null;
}

export interface CoreConnection extends QueryConnection {
    readonly core: CrestCore;
    /** Crest's Chromium, which embeds each page's own surface. */
    readonly shell: ShellTransport | null;
}

/** Catalogs that a Settings tab or Setup needs before presenting its content. */
export interface SessionCatalogs {
    readonly settings: SettingsDestinations;
    readonly looks: HeldAnswer<LookTiles>;
}

interface SessionSource extends CoreConnection {
    /** The running build's installer metadata, when packaged. */
    readonly installedBuild: ShellUpdateSettings | null;
    /** The device platform this host runs on, carrying platform capability facts from the core. */
    readonly platform: DevicePlatform;
    /** This device's appearance, kept current from the core's `DeviceAppearanceChanged`. */
    readonly appearance: WindowAppearance;
    /** Cached favicon and site-theme colors answered by the core for pinned tiles. */
    readonly faviconColors: FaviconColorReader;
    /** The paint each Space wears as this window draws it, dimmed or its own. */
    readonly paints: SpacePaints;
    readonly workspaceId: string;
    /** The core's window: this one, or for a Quick Window the browser window its pages open beside. */
    readonly windowId: string;
    /** What the window does as the kind of window the shell opened. */
    readonly role: WindowRole;
    /** The identity the shell gives this window, which is `windowId` but for a Quick Window. */
    readonly shellWindowId: string;
    /** What a Quick Window shows; null for any other window. */
    readonly quick: QuickWindowRequest | null;
    /** The development engine's frames, outside Crest's Chromium. */
    readonly engine: DevEngine | null;
    readonly guests: ComparisonGuests | null;
    /** Set once the window is closing, when it opens no more pages. */
    readonly closing: { current: boolean };
    /** The launch this window holds back for first-run Setup, until Setup finishes and opens it. */
    readonly setup: { current: HeldLaunch | null };
    readonly catalogs: Promise<SessionCatalogs>;
}

/** A launch held for Setup: the setup it opens, and the windows it opens once Setup finishes. */
export interface HeldLaunch {
    readonly entry: SetupEntry;
    readonly plan: LaunchWindowPlan;
}

// #endregion

/** The core workspace and the objects a window follows while it is open. */
export class Session implements CoreConnection {
    // #region Variables

    private readonly source: SessionSource;
    private preparedCatalogs: SessionCatalogs | null = null;
    private readonly followWindow = this.follow(() => this.core.state.windowVersion);
    private readonly followTransfers = this.follow(() => this.core.state.downloads);
    private readonly followMembership = this.follow(() => this.core.state.downloadMembershipVersion);
    private readonly followEngine = createSubscriber((update) => this.engine?.subscribe(update));

    private readonly pageActivity = this.snapshot("pages", "pageActivityVersion");
    public readonly searchCatalog = this.snapshot("search");
    public readonly deletionsEnded = this.snapshot("deletionsEnded");
    public readonly engines = this.snapshot("engines");
    public readonly passwordRevision = this.snapshot("passwordRevision");
    public readonly sidebarVersion = this.snapshot("sidebarVersion");
    public readonly pages = this.snapshot("pages", "pageVersion");
    public readonly pageMembership = this.snapshot("pages", "pageMembershipVersion");
    public readonly sitePermissions = this.snapshot("sitePermissions", "sitePermissionRevision");
    public readonly shortcuts = this.snapshot("shortcuts");
    public readonly links = this.snapshot("links");
    public readonly filterLists = this.snapshot("filterLists");
    public readonly downloadPreferences = this.snapshot("downloadPreferences");

    public readonly core: CrestCore;
    public readonly installedBuild: ShellUpdateSettings | null;
    public readonly platform: DevicePlatform;
    public readonly appearance: WindowAppearance;
    public readonly faviconColors: FaviconColorReader;
    public readonly historySwipes: PageHistorySwipes;
    public readonly paints: SpacePaints;
    public readonly workspaceId: string;
    public readonly windowId: string;
    public readonly role: WindowRole;
    public readonly shellWindowId: string;
    public readonly quick: QuickWindowRequest | null;
    public readonly engine: DevEngine | null;
    public readonly guests: ComparisonGuests | null;
    public readonly closing: { current: boolean };
    public readonly setup: { current: HeldLaunch | null };
    /** Settles once Settings and Setup can use their session catalogs. */
    public readonly catalogs: Promise<SessionCatalogs>;

    /** The installer's reported version, or the interface build's version in a development session. */
    public get buildVersion(): string {
        return this.installedBuild?.version ?? __CREST_VERSION__;
    }

    /** Catalogs already answered, if their consumers can draw immediately. */
    public get readyCatalogs(): SessionCatalogs | null {
        return this.preparedCatalogs;
    }

    /** The catalogs after the surface preparing them has waited for its answers. */
    public get presentedCatalogs(): SessionCatalogs {
        if (!this.preparedCatalogs) throw new Error("The window's presentation catalogs are still pending.");
        return this.preparedCatalogs;
    }

    /** The look the sidebar's widgets show in: the one the person picked, or the one the platform starts with. */
    public get widgetLook(): WidgetLook {
        return this.appearance.current.widgetLook ?? this.platform.standardWidgetLook;
    }

    /** The native transport, established before mounting the window, or null in a development browser. */
    public get shell(): ShellTransport | null {
        return this.source.shell;
    }

    /** The window model revision, independent of transfer progress. */
    public get coreVersion(): number {
        this.followWindow();
        return this.core.state.windowVersion;
    }

    /** The read model. Derive the records read from its maps, which change in place. */
    public get state(): Omit<CoreState, "downloads" | "downloadRows"> {
        this.followWindow();
        return this.core.state;
    }

    public get transfers(): Pick<CoreState, "downloads" | "downloadRows"> {
        this.followTransfers();
        return this.core.state;
    }

    /** Only arrivals and removals change download feedback. */
    public get downloadMembership(): CoreState["downloads"] {
        this.followMembership();
        return this.core.state.downloads;
    }

    /** The development engine's frames' version, followed as the core's is. */
    public get engineVersion(): number {
        this.followEngine();
        return this.engine?.version ?? 0;
    }

    // #endregion

    // #region Constructors

    public constructor(source: SessionSource) {
        this.source = source;
        this.core = source.core;
        this.installedBuild = source.installedBuild;
        this.platform = source.platform;
        this.appearance = source.appearance;
        this.faviconColors = source.faviconColors;
        this.paints = source.paints;
        this.workspaceId = source.workspaceId;
        this.windowId = source.windowId;
        this.role = source.role;
        this.shellWindowId = source.shellWindowId;
        this.quick = source.quick;
        this.engine = source.engine;
        this.guests = source.guests;
        this.closing = source.closing;
        this.setup = source.setup;
        this.historySwipes = new PageHistorySwipes(this);
        this.catalogs = source.catalogs.then((catalogs) => {
            this.preparedCatalogs = catalogs;
            return catalogs;
        });
    }

    // #endregion

    // #region Actions - Reading

    public isPageLive(id: string | null): boolean {
        return id !== null && this.pageActivity().get(id)?.phase === PagePhase.live;
    }

    public isPageLoading(id: string | null): boolean {
        return id !== null && this.pageActivity().get(id)?.live.isLoading === true;
    }

    /** Immutable snapshots track identity. In-place maps track their own revision. */
    private snapshot<K extends keyof CoreState>(key: K, revision: keyof CoreState = key): () => CoreState[K] {
        const follow = this.follow(() => this.core.state[revision]);
        return () => {
            follow();
            return this.core.state[key];
        };
    }

    private follow<T>(read: () => T): () => void {
        return createSubscriber((update) => {
            let previous = read();
            return this.core.state.subscribe(() => {
                const current = read();
                if (current === previous) return;
                previous = current;
                update();
            });
        });
    }

    // #endregion
}
