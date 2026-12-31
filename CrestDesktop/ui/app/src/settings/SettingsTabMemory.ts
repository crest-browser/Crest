import type { SpaceState } from "@crest/contracts";

import { residentNativeTabs } from "../native-tabs";
import type { SettingsDestinations } from "./SettingsDestinations";
import type { SettingsTabPlace } from "./SettingsNavigation.svelte";

// #region Types

/** What one Settings tab keeps while it stays open, as the Mac's BrowserSettingsTabState does. */
export interface SettingsTabState extends SettingsTabPlace {
    readonly scrolls: Map<string, number>;
}

// #endregion

/** Remembers the Settings tabs of this window, even when another tab is showing. */
export class SettingsTabMemory {
    // #region Static Variables

    /** The Settings tabs of this window. */
    public static readonly shared = new SettingsTabMemory();

    // #endregion

    // #region Variables

    /** Each tab's navigation and page scroll positions. */
    private readonly states = new Map<string, SettingsTabState>();

    // #endregion

    // #region Constructors

    /** Starts with no Settings tabs held. */
    private constructor() {}

    // #endregion

    // #region Actions - Retaining tabs

    /** Recovers a tab's previous place or starts it on General. */
    public place(tabId: string, catalog: SettingsDestinations): SettingsTabState {
        const previous = this.states.get(tabId);
        if (previous) return previous;
        const state: SettingsTabState = {
            selection: { destination: catalog.home },
            spaceTab: catalog.spaceHome,
            taken: 0,
            scrolls: new Map(),
        };
        this.states.set(tabId, state);
        return state;
    }

    /** Marks the tab loaded while its Settings state lives. */
    public markResident(tabId: string): void {
        residentNativeTabs.add(tabId);
    }

    /** Releases a Settings tab's resident view state. */
    public release(tabId: string): void {
        if (this.states.delete(tabId)) residentNativeTabs.delete(tabId);
    }

    /** Forgets closed Settings tabs. */
    public forgetClosed(spaces: readonly SpaceState[]): void {
        if (!this.states.size) return;
        const missing = new Set(this.states.keys());
        for (const space of spaces) {
            for (const tab of space.tabs) {
                missing.delete(tab.id);
                if (!missing.size) return;
            }
        }
        for (const id of missing) this.release(id);
    }

    // #endregion
}
