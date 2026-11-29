import {
    BrowsingDataCategory,
    BrowsingDataRange,
    ClearHistory,
    DeleteBrowsingData,
    type SpaceState,
} from "@crest/contracts";

import type { Session } from "../boot";
import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
import { deletion } from "../shell/site-control.svelte";
import { BrowsingDataClearQuestion } from "./BrowsingDataClearQuestion";
import { ephemeral, listed, send, type WebsiteData } from "./space-privacy.svelte";

// #region Types

/** What one clearing was asked to clear, which it clears however the choices move meanwhile. */
export interface BrowsingDataClearRequest {
    readonly space: SpaceState;
    readonly range: BrowsingDataRange;
    readonly chosen: readonly BrowsingDataCategory[];
}

// #endregion

/**
 * Clearing what a Space browsed, as the Mac's BrowserClearBrowsingDataSection
 * does: the time range and the categories chosen, the question it asks
 * first on the window's sheet, and the clearing itself, where the core
 * clears the Space's history and every engine what it keeps for the Space's
 * profile; other Spaces, passwords, extensions, downloads and permissions
 * stay. It says afterwards whether everything was cleared.
 */
export class BrowsingDataClearing {
    // #region Variables

    private readonly session: Session;
    private readonly sites: WebsiteData;

    /** The time range to clear. */
    public range = $state.raw(BrowsingDataRange.lastHour);

    private categories = $state.raw<ReadonlySet<BrowsingDataCategory>>(new Set(BrowsingDataCategory.all));
    private clearing = $state(false);

    /** Whether the last clearing cleared everything, or null before one, or once the choices change. */
    private cleared = $state<boolean | null>(null);

    /** The categories chosen, in the Mac's order. */
    public readonly chosen = $derived(BrowsingDataCategory.all.filter((category) => this.categories.has(category)));

    /** Whether Clear can be pressed: something is chosen and no clearing runs. */
    public get canClear(): boolean {
        return this.chosen.length > 0 && !this.clearing;
    }

    /** Whether the line after the last clearing shows. */
    public get showsOutcome(): boolean {
        return this.cleared !== null;
    }

    /** The symbol the line after the last clearing leads with. */
    public get outcomeSymbol(): string {
        return this.cleared === false ? "exclamationmark.triangle" : "checkmark";
    }

    /** What the line after the last clearing says. */
    public get outcomeText(): string {
        return this.cleared === false ? " Couldn’t clear everything" : " Cleared";
    }

    // #endregion

    // #region Constructors

    /** Clears for the window open over `session`, listing `sites` again once a clearing ends. */
    public constructor(session: Session, sites: WebsiteData) {
        this.session = session;
        this.sites = sites;
    }

    // #endregion

    // #region Actions - Choosing

    public chooseRange(range: BrowsingDataRange): void {
        this.range = range;
        this.cleared = null;
    }

    /** Whether `category` is chosen. */
    public includes(category: BrowsingDataCategory): boolean {
        return this.categories.has(category);
    }

    /** Chooses `category`, or leaves it out. */
    public include(category: BrowsingDataCategory, on: boolean): void {
        const next = new Set(this.categories);
        if (on) next.add(category);
        else next.delete(category);
        this.categories = next;
        this.cleared = null;
    }

    // #endregion

    // #region Actions - Clearing

    /** Asks the person, on the window's question sheet, before clearing what is chosen in `space`. */
    public ask(space: SpaceState): void {
        const request = { space, range: this.range, chosen: this.chosen };
        WindowQuestions.of(this.session)?.ask(
            new BrowsingDataClearQuestion(this, request, listed(request.chosen.map((category) => category.title))),
        );
    }

    /** Clears what `request` asked to clear. */
    public async clear(request: BrowsingDataClearRequest): Promise<void> {
        if (request.chosen.length === 0 || this.clearing) return;
        const session = this.session;
        this.clearing = true;
        let cleared = true;
        if (request.chosen.some((category) => category.clearsHistory)) {
            cleared = await send(
                session,
                ClearHistory({ workspaceId: session.workspaceId, spaceId: request.space.id, range: request.range }),
            );
        }
        const requestId = crypto.randomUUID();
        const erased = await session.core
            .send(
                DeleteBrowsingData({
                    requestId,
                    profileId: request.space.profileId,
                    ephemeral: ephemeral(session),
                    range: request.range,
                    categories: request.chosen,
                }),
            )
            .then(
                () => deletion(session.core, requestId),
                () => false,
            );
        this.cleared = cleared && erased;
        this.clearing = false;
        this.sites.read();
    }

    // #endregion
}
