import type { DevicePlatform, LaunchWindowPlan, LookTiles, SetupEntry } from "@crest/contracts";
import type { CoreState } from "@crest/core-client";
import type { CrestCore, ShellTransport } from "@crest/core-client";

import type { WindowAppearance } from "./appearance/WindowAppearance.svelte";
import type { ComparisonGuests } from "./comparison/ComparisonGuests";
import { CoreVersions } from "./core/CoreVersions";
import type { HeldAnswer } from "./core/HeldAnswer.svelte";
import type { DevEngine } from "./dev-engine/DevEngine";
import type { SettingsDestinations } from "./settings/SettingsDestinations";
import type { FaviconColorReader } from "./shell/Sidebar/FaviconColorReader";
import type { SpacePaints } from "./spaces/SpacePaints.svelte";

// #region Types

/** What a question to the core goes through: the core, and in Crest's Chromium the shell that hosts it. */
export interface CoreConnection {
    readonly core: CrestCore;
    /** Crest's Chromium, which embeds each page's own surface. */
    readonly shell: ShellTransport | null;
}

interface SessionSource extends CoreConnection {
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

/** The core workspace and the objects a window follows while it is open. */
export class Session implements CoreConnection {
    // #region Variables

    private readonly source: SessionSource;
    private versions?: CoreVersions;

    public readonly core: CrestCore;
    public readonly platform: DevicePlatform;
    public readonly appearance: WindowAppearance;
    public readonly faviconColors: FaviconColorReader;
    public readonly paints: SpacePaints;
    public readonly workspaceId: string;
    public readonly windowId: string;
    public readonly engine: DevEngine | null;
    public readonly guests: ComparisonGuests | null;
    public readonly closing: { current: boolean };
    public readonly setup: { current: HeldLaunch | null };
    public readonly settingsCatalog: SettingsDestinations;
    public readonly lookTiles: HeldAnswer<LookTiles>;

    /** The shell transport can become available after the window opens. */
    public get shell(): ShellTransport | null {
        return this.source.shell;
    }

    /** The core's version, followed after each batch it publishes. */
    public get coreVersion(): number {
        return this.followed.coreVersion;
    }

    /** The read model. Derive the records read from its maps, which change in place. */
    public get state(): CoreState {
        return this.followed.state;
    }

    /** The development engine's frames' version, followed as the core's is. */
    public get engineVersion(): number {
        return this.followed.engineVersion;
    }

    private get followed(): CoreVersions {
        return (this.versions ??= new CoreVersions(this));
    }

    // #endregion

    // #region Constructors

    public constructor(source: SessionSource) {
        this.source = source;
        this.core = source.core;
        this.platform = source.platform;
        this.appearance = source.appearance;
        this.faviconColors = source.faviconColors;
        this.paints = source.paints;
        this.workspaceId = source.workspaceId;
        this.windowId = source.windowId;
        this.engine = source.engine;
        this.guests = source.guests;
        this.closing = source.closing;
        this.setup = source.setup;
        this.settingsCatalog = source.settingsCatalog;
        this.lookTiles = source.lookTiles;
    }

    // #endregion
}
