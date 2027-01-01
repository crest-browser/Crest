import { untrack } from "svelte";

import {
    LookChoices,
    type SettingsDestination as SettingsPageDestination,
    SettingsSpaceTab,
    type SpaceState,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import { PreparedAnswer } from "../core/PreparedAnswer";
import type { Session } from "../Session";
import { LinkPreferencesAdoption } from "./LinkPreferencesAdoption.svelte";
import { type SettingsDestination as SettingsSelection, SettingsRequests } from "./SettingsRequests.svelte";
import { type SettingsPageQuestion, WindowSettingsPage } from "./WindowSettingsPage.svelte";

// #region Types

/** What a Settings tab keeps of where it is while it stays open: its page, its Space page's tab, its last request. */
export interface SettingsTabPlace {
    selection: SettingsSelection;
    spaceTab: SettingsSpaceTab;
    taken: number;
}

// #endregion

/**
 * Where one Settings tab is, as the Mac's BrowserSettingsTabState keeps its
 * selection: the page or Space page it shows and the tab a Space's page
 * shows. A page the core describes, and a tab of a Space's page it
 * describes, is asked of the core before it takes the place of the one shown,
 * so the page shown stays whole until the next one's answer is in, and then
 * its title and rows change together; a tab drawn by hand changes at once,
 * except a Space's Appearance tab, whose look's choices (`LookChoices`) are
 * asked first in the same way, so it too is whole from its first frame. Settings itself shows once its first page is in. The tab takes
 * the requests the window makes of it (`SettingsRequests`).
 */
export class SettingsNavigation {
    // #region Variables

    private readonly session: Session;
    private readonly kept: SettingsTabPlace;
    private readonly tabId: string;
    private readonly links: LinkPreferencesAdoption;
    private shown: SettingsSelection;
    private prepared: PreparedAnswer<SettingsPageQuestion> | null = null;
    private preparedFor: SpaceState | undefined;
    private preparedChoices = $state.raw<PreparedAnswer<LookChoices> | null>(null);
    private shownTab: SettingsSpaceTab;
    private ready = $state(false);
    private asked = 0;
    private pending: { selection: SettingsSelection; tab: SettingsSpaceTab } | null = null;

    /** What the tab shows. */
    public get selection(): SettingsSelection {
        return this.shown;
    }

    /** The core's answer for the look of the Space page shown, asked before its Appearance tab showed, or null. */
    public get preparedLook(): PreparedAnswer<LookChoices> | null {
        return this.preparedChoices;
    }

    /** The tab a Space's page shows, kept as the selection moves between Spaces. */
    public get spaceTab(): SettingsSpaceTab {
        return this.shownTab;
    }

    /** Whether the first page is in, before which Settings shows nothing rather than an empty page. */
    public get isReady(): boolean {
        return this.ready;
    }

    // #endregion

    // #region Constructors

    /** The navigation of the Settings tab `tabId`, which keeps where it is in `kept` while it stays open. */
    public constructor(session: Session, tabId: string, kept: SettingsTabPlace) {
        this.session = session;
        this.tabId = tabId;
        this.kept = kept;
        this.links = new LinkPreferencesAdoption(session);
        this.shown = $state.raw(kept.selection);
        this.shownTab = $state.raw(kept.spaceTab);
        if (!untrack(() => this.takeRequest())) this.show(kept.selection);
        // An old view must not overwrite a remounted tab's remembered place.
        $effect(() => () => {
            this.asked++;
        });
        $effect(() => {
            this.takeRequest();
        });
        $effect(() => {
            const catalog = session.presentedCatalogs.settings;
            // Recheck the latest request if the registered engines change during preparation.
            void catalog.spaceTabs;
            untrack(() => this.show(this.pending?.selection ?? this.shown, this.pending?.tab ?? this.shownTab));
        });
    }

    // #endregion

    // #region Actions - Showing

    /** Hand the answer to the first mount only. A relock or reassignment replaces the Space snapshot. */
    public takePage(question: SettingsPageQuestion): PreparedAnswer<SettingsPageQuestion> | null {
        const prepared = this.prepared;
        const owner = this.preparedFor;
        this.prepared = null;
        this.preparedFor = undefined;
        if (!prepared || prepared.isStale || prepared.question.workspaceId !== question.workspaceId) return null;
        const requested = prepared.question;
        if ("destination" in question)
            return "destination" in requested && requested.destination === question.destination ? prepared : null;
        if (!("tab" in requested) || requested.tab !== question.tab || requested.spaceId !== question.spaceId)
            return null;
        return owner && owner === this.session.core.state.space(question.workspaceId, question.spaceId)
            ? prepared
            : null;
    }

    /** Shows `selection` on `tab`, once the core has answered for it where it describes what shows. */
    public show(selection: SettingsSelection, tab: SettingsSpaceTab = this.shownTab): void {
        const catalog = this.session.presentedCatalogs.settings;
        if ("destination" in selection) {
            const page = catalog.path(selection.destination).page;
            selection = { destination: page };
        }
        if (!catalog.spaceTabs.includes(tab)) tab = catalog.spaceHome;
        if (this.pending && SettingsNavigation.same(this.pending.selection, selection) && this.pending.tab === tab)
            return;
        if (this.ready && SettingsNavigation.same(this.shown, selection) && this.shownTab === tab) {
            if (this.pending) {
                this.asked++;
                this.pending = null;
            }
            return;
        }
        this.pending = { selection, tab };
        const ticket = ++this.asked;
        void this.reach(selection, tab, ticket).finally(() => {
            if (this.asked === ticket) this.pending = null;
        });
    }

    private static same(left: SettingsSelection, right: SettingsSelection): boolean {
        if ("destination" in left) return "destination" in right && left.destination === right.destination;
        return "spaceId" in right && left.spaceId === right.spaceId;
    }

    /** Shows Settings' `destination` page, once the core has answered for it where it describes the page. */
    public showPage(destination: SettingsPageDestination): void {
        this.show({ destination });
    }

    /** Shows `tab` of the page of the Space `spaceId`, once what it shows is in. */
    public showSpace(spaceId: string, tab: SettingsSpaceTab): void {
        this.show({ spaceId }, tab);
    }

    /** Shows `tab` on a Space's page, now and as the selection moves between Spaces, once what it shows is in. */
    public showSpaceTab(tab: SettingsSpaceTab): void {
        this.show(this.shown, tab);
    }

    /**
     * Shows `selection` on `tab` once the answers for what shows are in. A
     * question the core refuses shows without its answer; any other failure,
     * such as an answer that cannot be read, was reported where it happened
     * and leaves the page shown as it is.
     */
    private async reach(selection: SettingsSelection, tab: SettingsSpaceTab, ticket: number): Promise<void> {
        const question = this.question(selection, tab);
        let prepared: PreparedAnswer<SettingsPageQuestion> | null = null;
        let choices: PreparedAnswer<LookChoices> | null = null;
        let owner: SpaceState | undefined;
        if (question) {
            await this.links.adopted();
            if (ticket !== this.asked) return;
            if ("tab" in question) owner = this.session.core.state.space(question.workspaceId, question.spaceId);
            if ("destination" in question || (owner && !owner.isLocked && !owner.isDeleting))
                prepared = await WindowSettingsPage.prepare(this.session, question).catch(
                    SettingsNavigation.refusedAsNone,
                );
        }
        if ("spaceId" in selection && tab === SettingsSpaceTab.appearance) {
            const space = this.session.core.state.space(this.session.workspaceId, selection.spaceId);
            if (space)
                choices = await PreparedAnswer.ask(
                    this.session.core,
                    LookChoices({ look: space.settings.look, step: null }),
                ).catch(SettingsNavigation.refusedAsNone);
        }
        if (ticket !== this.asked) return;
        if ("spaceId" in selection && !this.session.core.state.space(this.session.workspaceId, selection.spaceId)) {
            this.showPage(this.session.presentedCatalogs.settings.home);
            return;
        }
        this.kept.selection = selection;
        this.kept.spaceTab = tab;
        this.shown = selection;
        this.shownTab = tab;
        this.prepared = prepared;
        this.preparedFor = prepared ? owner : undefined;
        this.preparedChoices = choices;
        this.ready = true;
    }

    /** No answer for a question the core refused; any other failure goes on. */
    private static refusedAsNone(error: unknown): null {
        if (error instanceof CoreRejection) return null;
        throw error;
    }

    /** What the core is asked for `selection`'s page, or for `tab` of a Space's page, or null where the core describes neither. */
    private question(selection: SettingsSelection, tab: SettingsSpaceTab): SettingsPageQuestion | null {
        const destination = "destination" in selection ? selection.destination : null;
        if (destination) {
            return destination.describesPage ? WindowSettingsPage.destinationQuestion(this.session, destination) : null;
        }
        const spaceId = "spaceId" in selection ? selection.spaceId : null;
        if (!spaceId || !tab.describesPage) return null;
        return WindowSettingsPage.spaceTabQuestion(this.session, tab, spaceId);
    }

    /** Takes a request the window made of this tab, once, as the Mac's tab takes a newer request only. */
    private takeRequest(): boolean {
        const asked = SettingsRequests.shared.current;
        if (!asked || asked.tabId !== this.tabId || asked.revision <= this.kept.taken) return false;
        this.kept.taken = asked.revision;
        const destination = asked.destination;
        untrack(() => this.show(destination, "tab" in destination ? destination.tab : undefined));
        return true;
    }

    // #endregion
}
