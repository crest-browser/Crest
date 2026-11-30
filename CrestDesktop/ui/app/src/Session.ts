import type { DevicePlatform, LaunchWindowPlan, LookTiles, SetupEntry } from "@crest/contracts";
import type { CrestCore, ShellTransport } from "@crest/core-client";

import type { WindowAppearance } from "./appearance/WindowAppearance.svelte";
import type { ComparisonGuests } from "./comparison/ComparisonGuests";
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
