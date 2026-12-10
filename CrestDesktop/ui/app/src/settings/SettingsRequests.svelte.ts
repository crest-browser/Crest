import type { SettingsDestination as SettingsPageDestination, SettingsItem, SettingsSection } from "@crest/contracts";

// #region Types

/** Where a Settings tab is asked to go: one of its pages, or a Space's page, on the tab of it named. */
export type SettingsDestination =
    | { readonly kind: "page"; readonly destination: SettingsPageDestination }
    | { readonly kind: "space"; readonly spaceId: string; readonly tab?: string };

/**
 * A section of a page, and optionally one row in it, that the page scrolls to
 * and points out when it next shows them, as the Mac's `BrowserSettingsTarget`;
 * without a section, the page's top, which a settings link that names none
 * opens at rather than where the page was left.
 */
export interface SettingsTarget {
    readonly section: SettingsSection | null;
    readonly item: SettingsItem | null;
}

/**
 * One request for a Settings tab, which carries a revision so the tab takes
 * only a newer one, and the section or row a settings link names, if any.
 */
export interface SettingsRequest {
    readonly tabId: string;
    readonly destination: SettingsDestination;
    readonly target: SettingsTarget | null;
    readonly revision: number;
}

// #endregion

/**
 * Where a Settings tab is asked to go, from the palette's Settings Pages, a
 * settings link or a menu's Edit Space…: each request names its tab and
 * carries a revision, and the tab takes only a newer one, as the Mac's do.
 * Each window is its own document, so the document keeps one.
 */
export class SettingsRequests {
    // #region Static Variables

    public static readonly shared = new SettingsRequests();

    // #endregion

    // #region Variables

    private latest = $state.raw<SettingsRequest | null>(null);

    /** The latest request, or null before any. */
    public get current(): SettingsRequest | null {
        return this.latest;
    }

    // #endregion

    // #region Constructors

    private constructor() {}

    // #endregion

    // #region Actions - Requests

    /** Asks the Settings tab `tabId` to show `destination`, scrolled to `target` when a settings link names one. */
    public request(tabId: string, destination: SettingsDestination, target: SettingsTarget | null = null): void {
        this.latest = { tabId, destination, target, revision: (this.latest?.revision ?? 0) + 1 };
    }

    // #endregion
}
