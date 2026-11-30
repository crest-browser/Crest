import { untrack } from "svelte";

import { Timed } from "../animation/Timed";

// #region Types

interface ScrollMetrics {
    readonly offset: number;
    readonly content: number;
    readonly viewport: number;
}

// #endregion

/**
 * Tracks a sidebar tab list's scroll geometry, transient scroll indicator, and
 * animated page-down step, matching the Mac's `SidebarScrollAffordance`.
 */
export class SidebarScrollAffordanceModel {
    // #region Static Variables

    /** How long the list rests after a scroll before its indicator hides, as the Mac's idle deadline. */
    private static readonly idleAfter = 600;

    /** The Mac's animated step down: 85% of the list's height in 0.22 s, eased in and out. */
    private static readonly step = { share: 0.85, duration: 220 } as const;

    // #endregion

    // #region Variables

    private metrics: ScrollMetrics;
    private scrolling: boolean;

    /** The overlay element that shares its parent with the scrollable `.tab-list`. */
    public layer: HTMLDivElement | null;

    /** Whether the trailing scroll indicator is visible now. */
    public get showsIndicator(): boolean {
        return this.scrolling && this.maximum > 1;
    }

    /** The indicator thumb height, in pixels. */
    public get thumbHeight(): number {
        const track = this.track;
        return Math.min(track, Math.max(24, (track * this.metrics.viewport) / Math.max(1, this.metrics.content)));
    }

    /** The indicator thumb vertical translation, in pixels. */
    public get thumbOffset(): number {
        const track = this.track;
        const thumb = this.thumbHeight;
        const fraction = Math.min(1, Math.max(0, this.metrics.offset / Math.max(1, this.maximum)));
        return 4 + (track - thumb) * fraction;
    }

    private get maximum(): number {
        return Math.max(0, this.metrics.content - this.metrics.viewport);
    }

    private get track(): number {
        return Math.max(0, this.metrics.viewport - 8);
    }

    // #endregion

    // #region Constructors

    /** Begins observing the sibling tab list once `layer` mounts. */
    public constructor() {
        this.layer = $state<HTMLDivElement | null>(null);
        this.metrics = $state.raw<ScrollMetrics>({ offset: 0, content: 0, viewport: 0 });
        this.scrolling = $state(false);
        $effect(() => this.observe());
    }

    // #endregion

    // #region Actions - Scrolling

    /** Whether the "Show more tabs" bubble should be shown while `dragging` is false. */
    public showsBubble(dragging: boolean): boolean {
        const moreBelow = this.metrics.content > this.metrics.offset + this.metrics.viewport + 1;
        return moreBelow && !this.scrolling && !dragging;
    }

    /** Scrolls the tab list down by most of a viewport height, eased smoothly unless Reduce Motion is set. */
    public scrollDown(): void {
        const element = this.list();
        if (!element) return;
        const from = element.scrollTop;
        const to = Math.min(
            element.scrollHeight - element.clientHeight,
            from + element.clientHeight * SidebarScrollAffordanceModel.step.share,
        );
        if (Timed.reducesMotion()) {
            element.scrollTop = to;
            return;
        }
        const start = performance.now();
        const duration = SidebarScrollAffordanceModel.step.duration;
        const frame = (now: number): void => {
            const t = Math.min(1, (now - start) / duration);
            const eased = t < 0.5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2;
            element.scrollTop = from + (to - from) * eased;
            if (t < 1) requestAnimationFrame(frame);
        };
        requestAnimationFrame(frame);
    }

    private list(): HTMLElement | null {
        return this.layer?.parentElement?.querySelector<HTMLElement>(":scope > .tab-list") ?? null;
    }

    private measure(element: HTMLElement): void {
        const next: ScrollMetrics = {
            offset: element.scrollTop,
            content: element.scrollHeight,
            viewport: element.clientHeight,
        };
        const current = this.metrics;
        if (current.offset !== next.offset || current.content !== next.content || current.viewport !== next.viewport) {
            this.metrics = next;
        }
    }

    private observe(): (() => void) | undefined {
        const element = this.list();
        if (!element) return undefined;
        return untrack(() => {
            const sized = (): ScrollMetrics => ({
                offset: element.scrollTop,
                content: element.scrollHeight,
                viewport: element.clientHeight,
            });
            let last = sized();
            let idle = 0;
            const onScroll = (): void => {
                // A list that only grew or shrank moved without anyone scrolling it.
                const moved = element.scrollHeight === last.content && element.clientHeight === last.viewport;
                last = sized();
                if (moved) {
                    this.scrolling = true;
                    clearTimeout(idle);
                    idle = window.setTimeout(() => {
                        this.scrolling = false;
                    }, SidebarScrollAffordanceModel.idleAfter);
                }
                this.measure(element);
            };
            // A list that grew or shrank where it stands is the size the next scroll starts from;
            // one the change moved keeps the size before, so that move is not taken for a scroll.
            const laidOut = (): void => {
                if (element.scrollTop === last.offset) last = sized();
                this.measure(element);
            };
            element.addEventListener("scroll", onScroll, { passive: true });
            const observer = new ResizeObserver(laidOut);
            observer.observe(element);
            const rows = new MutationObserver(laidOut);
            rows.observe(element, { childList: true, subtree: true, attributes: true, attributeFilter: ["class"] });
            this.measure(element);
            return (): void => {
                element.removeEventListener("scroll", onScroll);
                observer.disconnect();
                rows.disconnect();
                clearTimeout(idle);
            };
        });
    }

    // #endregion
}
