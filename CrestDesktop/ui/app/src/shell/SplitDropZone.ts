import { FollowedStore } from "../core/FollowedStore";

interface SplitDropAim {
    readonly windowId: string | null;
    readonly index: number | null;
}

/**
 * Tracks where a lift from the sidebar would join a window's cards, as the
 * Mac's split drop zone resolves it: the window the lift is in, and the slot
 * among its cards in `0...cards.length`, or null while the lift aims elsewhere.
 * The Getting Started practice is a window of its own inside the guide's, so
 * neither row draws the other's drop.
 */
export class SplitDropZone {
    // #region Static Variables

    /** The shared split drop zone coordinated between the sidebar lift and page columns. */
    public static readonly shared = new SplitDropZone();

    // #endregion

    // #region Variables

    private aimed: SplitDropAim;
    private readonly listeners: Set<() => void>;
    private readonly readAimed: FollowedStore<SplitDropAim>;

    // #endregion

    // #region Constructors

    /** Creates an idle split drop zone. */
    public constructor() {
        this.aimed = { windowId: null, index: null };
        this.listeners = new Set();
        this.readAimed = new FollowedStore(
            (listener) => {
                this.listeners.add(listener);
                return () => this.listeners.delete(listener);
            },
            () => this.aimed,
        );
    }

    // #endregion

    // #region Actions - Aim

    /** Records the aimed insertion slot for `windowId`, or null when the lift aims elsewhere. */
    public set(index: number | null, windowId: string): void {
        if (index === this.aimed.index && (index === null || windowId === this.aimed.windowId)) return;
        this.aimed = { windowId: index === null ? null : windowId, index };
        for (const listener of this.listeners) listener();
    }

    /** The slot a lift in `windowId` would join its cards at, or null. */
    public indexFor(windowId: string): number | null {
        const current = this.readAimed.current;
        return current.windowId === windowId ? current.index : null;
    }

    /**
     * `BrowserSplitColumnLayout.insertionIndex`: how many cards the pointer has
     * passed the middle of, among the live row's cards, or null when the
     * pointer is not over the row. The row is the window's own, or the one
     * inside `practice` for a lift from the Getting Started practice's sidebar.
     */
    public static insertionIndex(x: number, y: number, practice: HTMLElement | null): number | null {
        const row = practice
            ? practice.querySelector<HTMLElement>(".page-columns")
            : document.querySelector<HTMLElement>(".space-content-page.live .page-columns");
        if (!row) return null;
        const bounds = row.getBoundingClientRect();
        if (x < bounds.left || x > bounds.right || y < bounds.top || y > bounds.bottom) return null;
        // A sidebar floating over the cards is the sidebar's.
        if (document.elementsFromPoint(x, y).some((element) => element.closest(".sidebar"))) return null;
        const cards = [...row.querySelectorAll<HTMLElement>(":scope > .page-column:not(.page-placeholder)")]
            .map((column) => column.getBoundingClientRect())
            .filter((rect) => rect.width > 0)
            .sort((left, right) => left.left - right.left);
        let passed = 0;
        for (const card of cards) {
            if (x <= card.left + card.width / 2) break;
            passed += 1;
        }
        return passed;
    }

    // #endregion
}
