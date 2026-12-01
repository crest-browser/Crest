import { untrack } from "svelte";

import {
    AddContentScript,
    DiscardStagedLink,
    LoadAddress,
    MovePage,
    NativeView,
    OpenPage,
    type PeekRequested,
    PromoteTransientPage,
    ReleasePage,
    StageLink,
    TabPlacement,
    TransientPresentation,
} from "@crest/contracts";

import { PresentationPickup } from "../animation/PresentationPickup";
import type { Session } from "../Session";
import { SpaceAccess } from "../spaces/SpaceAccess";
import { firstPaintScript } from "./peek-paint";
import { sampleAddress } from "./peek-sample";
import { ShownPage } from "./ShownPage";
import { SpaceCards } from "./SpaceCards";
import type { WindowContents } from "./WindowContents.svelte";

// #region Types

/** A Peek the window shows: a page the core opened for a link, over the page that followed it. */
export interface Peek {
    /** The Peek's own page, transient until it is kept as a tab. */
    readonly pageId: string;
    readonly sourcePageId: string | null;
    readonly sourceTabId: string;
    /** The Space the link was followed in, which Open In keeps the page in. */
    readonly spaceId: string;
    readonly url: string;
}

/**
 * How a Peek goes, which the window says as it closes it, as Motion's
 * `AnimatePresence` told its leaving children with `custom`, and what it
 * hears once the Peek has gone, as its `onExitComplete`.
 */
export interface PeekExit {
    /** Whether the Peek goes back into its link, rather than at once, as one kept as a tab does. */
    readonly animates: boolean;
    readonly pickup: number;
    onComplete(pageId: string): void;
}

// #endregion

/**
 * The Peek a link opened over the page that followed it, as the Mac's
 * `BrowserPagePool` keeps it: it shows while that page's tab is the one the
 * window shows. A Peek that goes back into its link lets its page go once it
 * has, and one kept as a tab, or closed by its page, leaves at once. Open In
 * keeps its page as a tab of a Space, which the window then shows.
 */
export class WindowPeek implements PeekExit {
    // #region Variables

    private readonly session: Session;
    private readonly contents: WindowContents;
    private readonly releasing = new Set<string>();
    private shown = $state.raw<Peek | null>(null);
    private returning = $state.raw<Peek | null>(null);
    private committedPage = $state<string | null>(null);
    private paintedPage = $state<string | null>(null);
    private exitAnimates = $state(true);
    private exitPickup = 0;
    private openings = 0;

    /** The shown Peek's expired page identity, stable across unrelated reports. */
    private readonly closedPageId = $derived.by(() => {
        const peek = this.shown;
        if (!peek) return null;
        const state = this.session.state;
        return state.closedTransientPages.has(peek.pageId) || !state.pages.has(peek.pageId) ? peek.pageId : null;
    });

    /** The page to release when the Peek's source no longer belongs to this window. */
    private readonly orphanPageId = $derived.by(() => {
        const peek = this.shown;
        if (!peek) return null;
        void this.session.coreVersion;
        return this.sourceAvailable(peek.spaceId, peek.sourceTabId) ? null : peek.pageId;
    });

    /** Whether a Peek's page is being kept as a tab, so the new tab opens no page of its own until it has. */
    public readonly adopting = { current: false };

    /** The Peek open over the page that followed its link, whether or not its tab shows now. */
    public get peek(): Peek | null {
        return this.shown;
    }

    /** Whether the Peek shows: its link's tab is the one the window shows. */
    public get isShown(): boolean {
        return this.shown !== null && this.shown.sourceTabId === this.contents.tabId;
    }

    /** Whether a Peek covers the toolbar, until one going back lands in its source tab. */
    public get coversToolbar(): boolean {
        return this.isShown || (this.returning !== null && this.returning.sourceTabId === this.contents.tabId);
    }

    /** The page the window's page commands act on while the Peek shows, or null. */
    public get commandPageId(): string | null {
        return this.isShown ? (this.shown?.pageId ?? null) : null;
    }

    public get animates(): boolean {
        return this.exitAnimates;
    }

    public get pickup(): number {
        return this.exitPickup;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, contents: WindowContents) {
        this.session = session;
        this.contents = contents;
        $effect(() => this.closeWhenGone());
    }

    // #endregion

    // #region Actions - Presenting

    /** A page asked to open a link in a Peek, which shows while the page's card is one the window shows. */
    public requested(request: PeekRequested): void {
        const source = this.session.core.state.pages.get(request.pageId);
        if (source?.tabId && this.liveCardPages().has(source.id)) {
            void this.present(source.spaceId, source.tabId, source.id, request.url, request.stagedLinkId);
        }
    }

    /**
     * Opens `url`, a link on the page `pageId`, in a Peek over that page's
     * tab, as the page's context menu's Open Link in Peek does, while the
     * page's card is one the window shows.
     */
    public openLink(pageId: string, url: string): void {
        const source = this.session.core.state.pages.get(pageId);
        if (source?.tabId && this.liveCardPages().has(source.id)) {
            void this.present(source.spaceId, source.tabId, source.id, url, null);
        }
    }

    /** The engine committed the Peek's first navigation. */
    public committed(pageId: string): void {
        if (pageId === this.shown?.pageId) this.committedPage = pageId;
    }

    /** The Peek's page painted its first frame. */
    public painted(pageId: string): void {
        if (pageId === this.shown?.pageId) this.paintedPage = pageId;
    }

    /** Whether the engine committed the Peek's page `pageId`. */
    public hasCommitted(pageId: string): boolean {
        return this.committedPage === pageId || this.session.guests?.committed.has(pageId) === true;
    }

    /** Whether the Peek's page `pageId` painted. */
    public hasPainted(pageId: string): boolean {
        return this.paintedPage === pageId || this.session.guests?.painted.has(pageId) === true;
    }

    /** Floats the sample Peek over the Settings tab the window shows, as the Mac's Test Peek does. */
    public presentSample(): void {
        const space = this.contents.space;
        const tab = this.contents.tab;
        if (
            space &&
            tab?.nativeView === NativeView.settings &&
            !SpaceAccess.shared.isLocked(this.session.core, space)
        ) {
            void this.present(space.id, tab.id, null, sampleAddress, null);
        }
    }

    private async present(
        spaceId: string,
        sourceTabId: string,
        sourcePageId: string | null,
        url: string,
        stagedLinkId: string | null,
    ): Promise<void> {
        const attempt = ++this.openings;
        // A link followed while a Peek is open takes its place.
        this.close(false);
        const { core, workspaceId, windowId } = this.session;
        const pageId = crypto.randomUUID();
        try {
            await core.send(
                OpenPage({
                    pageId,
                    workspaceId,
                    spaceId,
                    tabId: null,
                    windowId,
                    transient: TransientPresentation.peek,
                    openerPageId: sourcePageId,
                }),
            );
        } catch {
            this.discardLink(sourcePageId, stagedLinkId);
            return;
        }
        // The page's first load runs the link the source page staged, keeping its referrer and security.
        if (sourcePageId && stagedLinkId) {
            try {
                await core.send(StageLink({ pageId, sourcePageId, stagedLinkId, url }));
            } catch {
                this.discardLink(sourcePageId, stagedLinkId);
                this.release(pageId);
                return;
            }
        }
        if (attempt !== this.openings || !this.sourceAvailable(spaceId, sourceTabId)) {
            this.release(pageId);
            return;
        }
        this.exitAnimates = true;
        this.shown = { pageId, sourcePageId, sourceTabId, spaceId, url };
        if (this.session.shell) {
            await core
                .request(AddContentScript({ pageId, source: firstPaintScript, mainFrameOnly: true }))
                .catch(() => false);
            if (this.shown?.pageId !== pageId) return;
        }
        void core.send(LoadAddress({ pageId, url })).catch(() => undefined);
    }

    // #endregion

    // #region Actions - Closing

    /** Closes the Peek from the keyboard, as Esc and Close Tab do while it shows; answers whether one showed. */
    public closeFromKeyboard(): boolean {
        if (!this.isShown) return false;
        this.close(true, true, PresentationPickup.peekShortcut);
        return true;
    }

    /** Closes the Peek from its own close control. */
    public closeFromPointer(): void {
        this.close(true, true, PresentationPickup.peekPointer);
    }

    /** A Peek that went back into its link lets its page go once it has. */
    public onComplete(pageId: string): void {
        if (this.returning?.pageId === pageId) this.returning = null;
        if (this.releasing.delete(pageId)) this.release(pageId);
    }

    private close(animated: boolean, releases = true, pickup = 0): void {
        const current = this.shown;
        if (!current) return;
        this.exitAnimates = animated;
        this.exitPickup = pickup;
        if (animated) this.returning = current;
        if (releases && animated) this.releasing.add(current.pageId);
        if (releases && !animated) this.release(current.pageId);
        this.shown = null;
        // The keyboard goes back to the page beneath.
        requestAnimationFrame(() => ShownPage.focus());
    }

    /** A Peek whose page closed itself, or whose link's tab left, goes at once. */
    private closeWhenGone(): void {
        const closedPageId = this.closedPageId;
        const orphanPageId = this.orphanPageId;
        if (closedPageId || orphanPageId) untrack(() => this.close(false, closedPageId === null));
    }

    // #endregion

    // #region Actions - Keeping

    /**
     * Keeps the Peek's page as a tab of `spaceId`, which the window then
     * shows: the tab takes the live page where it can, or loads it afresh.
     */
    public async promote(spaceId: string): Promise<void> {
        const current = this.shown;
        if (!current || this.adopting.current) return;
        this.adopting.current = true;
        const { core, workspaceId, windowId } = this.session;
        try {
            await core.send(
                PromoteTransientPage({
                    workspaceId,
                    windowId,
                    pageId: current.pageId,
                    spaceId,
                    placement: TabPlacement.current,
                }),
            );
            const outcome = core.state.promotedTransientPages.get(current.pageId);
            if (!outcome) return;
            this.close(false, false);
            await core
                .send(
                    outcome.adoptsPage
                        ? MovePage({ pageId: current.pageId, workspaceId, spaceId, tabId: outcome.tabId, windowId })
                        : ReleasePage({ pageId: current.pageId, keepsState: false }),
                )
                .catch(() => undefined);
        } catch {
            // A refused promotion leaves the Peek as it was.
        } finally {
            this.adopting.current = false;
            this.contents.entered();
        }
    }

    // #endregion

    // #region Actions - Pages

    private release(pageId: string): void {
        void this.session.core.send(ReleasePage({ pageId, keepsState: false })).catch(() => undefined);
    }

    private discardLink(sourcePageId: string | null, stagedLinkId: string | null): void {
        if (!sourcePageId || !stagedLinkId) return;
        void this.session.core.send(DiscardStagedLink({ sourcePageId, stagedLinkId })).catch(() => undefined);
    }

    private sourceAvailable(spaceId: string, tabId: string): boolean {
        const space = this.session.core.state.workspaces.get(this.session.workspaceId)?.spaces.get(spaceId);
        return (
            !!space &&
            !SpaceAccess.shared.isLocked(this.session.core, space) &&
            space.tabs.some((tab) => tab.id === tabId)
        );
    }

    /** The live pages of the cards the window shows. */
    private liveCardPages(): Set<string> {
        const space = this.contents.space;
        const cards = space ? SpaceCards.inSpace(this.contents.window, space.id, this.contents.tabId).tabIds : [];
        return new Set(cards.flatMap((tabId) => this.contents.pageOf(tabId)?.id ?? []));
    }

    // #endregion
}
