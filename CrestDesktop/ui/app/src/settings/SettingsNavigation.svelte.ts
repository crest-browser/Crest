import { untrack } from "svelte";

import type { SettingsDestination as SettingsPageDestination, SettingsPageContent } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../boot";
import type { PreparedAnswer } from "../core/PreparedAnswer";
import { LinkPreferencesAdoption } from "./LinkPreferencesAdoption.svelte";
import { SettingsPageModel } from "./SettingsPageModel.svelte";
import { type SettingsDestination as SettingsSelection, SettingsRequests } from "./SettingsRequests.svelte";

// #region Types

/** Opens another page of Settings inside the tab, as a navigation row (`SettingsDestinationControl`) does. */
export interface SettingsPageNavigator {
    showPage(destination: SettingsPageDestination): void;
}

/** What a Settings tab keeps of where it is while it stays open: its page, its Space page's tab, its last request. */
export interface SettingsTabPlace<Tab extends string> {
    selection: SettingsSelection;
    spaceTab: Tab;
    taken: number;
}

// #endregion

/**
 * Where one Settings tab is, as the Mac's BrowserSettingsTabState keeps its
 * selection: the page or Space page it shows and the tab a Space's page
 * shows. A page the core describes is asked of the core before it takes the
 * place of the one shown, so the page shown stays whole until the next one's
 * answer is in, and then its title and rows change together; a page drawn by
 * hand changes at once. Settings itself shows once its first page is in. The
 * tab takes the requests the window makes of it (`SettingsRequests`).
 */
export class SettingsNavigation<Tab extends string> implements SettingsPageNavigator {
    // #region Variables

    private readonly session: Session;
    private readonly kept: SettingsTabPlace<Tab>;
    private readonly tabId: string;
    private readonly links: LinkPreferencesAdoption;
    private shown: SettingsSelection;
    private prepared = $state.raw<PreparedAnswer<SettingsPageContent> | null>(null);
    private shownTab: Tab;
    private ready = $state(false);
    private asked = 0;

    /** What the tab shows. */
    public get selection(): SettingsSelection {
        return this.shown;
    }

    /** The answer the core gave for the page shown, where the core describes it, which the page starts from. */
    public get preparedPage(): PreparedAnswer<SettingsPageContent> | null {
        return this.prepared;
    }

    /** The tab a Space's page shows, kept as the selection moves between Spaces. */
    public get spaceTab(): Tab {
        return this.shownTab;
    }

    /** Whether the first page is in, before which Settings shows nothing rather than an empty page. */
    public get isReady(): boolean {
        return this.ready;
    }

    // #endregion

    // #region Constructors

    /** The navigation of the Settings tab `tabId`, which keeps where it is in `kept` while it stays open. */
    public constructor(session: Session, tabId: string, kept: SettingsTabPlace<Tab>) {
        this.session = session;
        this.tabId = tabId;
        this.kept = kept;
        this.links = new LinkPreferencesAdoption(session);
        this.shown = $state.raw(kept.selection);
        this.shownTab = $state(kept.spaceTab);
        this.show(kept.selection);
        $effect(() => this.takeRequest());
    }

    // #endregion

    // #region Actions - Showing

    /** Shows `selection`, once the core has answered for it where it describes the page. */
    public show(selection: SettingsSelection): void {
        void this.reach(selection);
    }

    /** Shows Settings' `destination` page, once the core has answered for it where it describes the page. */
    public showPage(destination: SettingsPageDestination): void {
        this.show({ kind: "page", destination });
    }

    /** Shows `tab` on a Space's page, now and as the selection moves between Spaces. */
    public showSpaceTab(tab: Tab): void {
        this.kept.spaceTab = tab;
        this.shownTab = tab;
    }

    /**
     * Shows `selection` once its page's answer is in. A page the core refuses
     * shows without one; any other failure, such as an answer that cannot be
     * read, was reported where it happened and leaves the page shown as it is.
     */
    private async reach(selection: SettingsSelection): Promise<void> {
        const ticket = ++this.asked;
        const prepared = await this.prepare(selection).catch((error: unknown) => {
            if (error instanceof CoreRejection) return null;
            throw error;
        });
        // A later choice made meanwhile wins, so a slow answer never takes the page back.
        if (ticket !== this.asked) return;
        this.kept.selection = selection;
        this.shown = selection;
        this.prepared = prepared;
        this.ready = true;
    }

    /** The core's answer for `selection`'s page, where the core describes it; a page drawn by hand needs none. */
    private async prepare(selection: SettingsSelection): Promise<PreparedAnswer<SettingsPageContent> | null> {
        const destination = "destination" in selection ? selection.destination : null;
        if (!destination || !SettingsPageModel.describes(destination)) return null;
        await this.links.adopted();
        return SettingsPageModel.prepare(this.session, destination);
    }

    /** Takes a request the window made of this tab, once, as the Mac's tab takes a newer request only. */
    private takeRequest(): void {
        const asked = SettingsRequests.shared.current;
        untrack(() => {
            if (!asked || asked.tabId !== this.tabId || asked.revision <= this.kept.taken) return;
            this.kept.taken = asked.revision;
            this.show(asked.destination);
            // A request for a Space's page may name its tab, as Extensions does.
            if ("tab" in asked.destination && asked.destination.tab) this.showSpaceTab(asked.destination.tab as Tab);
        });
    }

    // #endregion
}
