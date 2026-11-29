import type { WindowAppearance } from "../appearance/WindowAppearance.svelte";
import { PreviewSubject } from "./PreviewSubject";

// #region Types

/** The tab a card shows, and the row it stands beside. */
export interface ShownPreview {
    readonly subject: PreviewSubject;
    readonly id: string;
    readonly row: DOMRect;
}

type Point = { readonly x: number; readonly y: number };

interface RowEvents {
    onpointerenter(event: PointerEvent & { currentTarget: EventTarget & HTMLElement }): void;
    onpointerleave(event: PointerEvent): void;
}

// #endregion

/**
 * The Mac's BrowserTabPreviewState: which tab's card shows, from where the
 * pointer rests. A row rested on for half a second shows its tab's card;
 * while a card shows, another row takes it after 120 ms, or 350 ms while the
 * pointer crosses rows on its way into the card; the card goes 150 ms after
 * the pointer leaves both the row and the card. A card put away by a key, a
 * press or a scroll stays away until the pointer enters a row again.
 */
export class PreviewState {
    // #region Static Variables

    /** The preview shared by the window's sidebar and page area. */
    public static readonly shared = new PreviewState();

    private static readonly timing = { rest: 500, move: 120, aim: 350, leave: 150 };

    // #endregion

    // #region Variables

    /** Whether the folder card is held by an active search. */
    public held: boolean;

    /** Whether previews can appear in this window. */
    public enabled: boolean;

    /** The appearance preferences for the sidebar this preview belongs to. */
    public appearance: WindowAppearance | null;

    /** The preview element that the pointer can aim for. */
    public card: HTMLElement | undefined;

    private visible: ShownPreview | null;
    private timer: number;
    private resting: string | null;
    private onCard: boolean;
    /** Whether the pointer has gone onto the page since it last rested on a row or the card. */
    private onPage: boolean;
    /** Where the pointer left the shown row, for telling a crossing on the way into the card. */
    private leftAt: Point | null;

    /** The target beside whose row the preview stands. */
    public get shown(): ShownPreview | null {
        return this.visible;
    }

    // #endregion

    // #region Constructors

    /** Starts with no card, ready to track the pointer when the sidebar enables it. */
    public constructor() {
        this.held = false;
        this.enabled = false;
        this.appearance = null;
        this.card = undefined;
        this.visible = $state.raw<ShownPreview | null>(null);
        this.timer = 0;
        this.resting = null;
        this.onCard = false;
        this.onPage = false;
        this.leftAt = null;
    }

    // #endregion

    // #region Actions - Rows

    /** Gives a sidebar row the pointer events for its target. */
    public static rowEvents(id: string, name?: string, state = PreviewState.shared): RowEvents {
        const subject = PreviewSubject.named(name);
        return {
            onpointerenter: (event) =>
                state.rest(subject, id, event.currentTarget, { x: event.clientX, y: event.clientY }),
            onpointerleave: (event) => state.leave(id, { x: event.clientX, y: event.clientY }),
        };
    }

    // #endregion

    // #region Actions - Preview

    /**
     * The pointer moved onto the page beside the sidebar, which tells the
     * interface nothing of the pointer itself: it left the row it rested on.
     */
    public pointerOnPage(pointer: Point): void {
        // The first move says it; the moves after it only wait out the leave.
        if (this.onPage) return;
        this.onPage = true;
        if (this.resting) this.leave(this.resting, pointer);
        this.onCard = false;
        this.scheduleLeave();
    }

    /** The pointer came to rest on a tab's row. */
    private rest(subject: PreviewSubject, id: string, row: HTMLElement, pointer: Point): void {
        const allowed = subject.allowed(this.appearance?.current);
        if (!this.enabled || this.held || !allowed) return;
        if (this.resting === id) return;
        this.resting = id;
        this.onPage = false;
        clearTimeout(this.timer);
        const delay = !this.visible
            ? PreviewState.timing.rest
            : this.aimsAtCard(pointer)
              ? PreviewState.timing.aim
              : PreviewState.timing.move;
        this.timer = window.setTimeout(() => {
            if (this.resting !== id || !row.isConnected) return;
            this.show({ subject, id, row: row.getBoundingClientRect() });
        }, delay);
    }

    /** The pointer left a tab's row. */
    private leave(id: string, pointer: Point): void {
        if (this.resting === id) this.resting = null;
        if (this.visible?.id === id) this.leftAt = pointer;
        this.scheduleLeave();
    }

    /** Keeps the card open while the pointer is over its content. */
    public enterCard(): void {
        this.onCard = true;
        this.onPage = false;
        clearTimeout(this.timer);
    }

    /** Schedules dismissal after the pointer leaves the card. */
    public leaveCard(): void {
        this.onCard = false;
        this.scheduleLeave();
    }

    /** Lets go of a card a search held, which then goes as it would have, once the pointer is off it. */
    public release(): void {
        if (!this.held) return;
        this.held = false;
        this.scheduleLeave();
    }

    /** Puts the card away until the pointer enters a row again. */
    public dismiss(): void {
        if (!this.visible && !this.resting) return;
        this.resting = null;
        clearTimeout(this.timer);
        this.show(null);
    }

    private scheduleLeave(): void {
        clearTimeout(this.timer);
        this.timer = window.setTimeout(() => {
            if (!this.held && !this.onCard && !this.resting) this.show(null);
        }, PreviewState.timing.leave);
    }

    private show(next: ShownPreview | null): void {
        if (next === null) {
            this.onCard = false;
            this.onPage = false;
            this.held = false;
        }
        this.visible = next;
    }

    /** Whether the pointer is inside the triangle from where it left the row to the card's near edge. */
    private aimsAtCard(pointer: Point): boolean {
        const card = this.card?.getBoundingClientRect();
        const from = this.leftAt;
        if (!card || !from) return false;
        const a = from;
        const edge = from.x > card.right ? card.right : card.left;
        const b = { x: edge, y: card.top };
        const c = { x: edge, y: card.bottom };
        const d1 = this.side(pointer, a, b);
        const d2 = this.side(pointer, b, c);
        const d3 = this.side(pointer, c, a);
        return !((d1 < 0 || d2 < 0 || d3 < 0) && (d1 > 0 || d2 > 0 || d3 > 0));
    }

    private side(p: Point, q: Point, r: Point): number {
        return (p.x - r.x) * (q.y - r.y) - (q.x - r.x) * (p.y - r.y);
    }

    // #endregion
}
