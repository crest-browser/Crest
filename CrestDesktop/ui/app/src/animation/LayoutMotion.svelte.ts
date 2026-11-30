import { untrack } from "svelte";

import type { Timing } from "./MotionTypes";
import { Timed } from "./Timed";

// #region Types

/** What a layout motion moves, and on what. */
export interface LayoutMotionOptions {
    /** The element that moves, such as a `bind:this` target. */
    readonly element: () => HTMLElement | null | undefined;
    /**
     * Reads what moves it: each time it reads something new, the element
     * moves from its old frame to its new one. Only what this component
     * renders runs after this measures; a move a parent causes is drawn there.
     */
    readonly track: () => unknown;
    /** The spring or curve it moves on, or null for a change that jumps. */
    readonly timing: () => Timing | null;
    /** Whether it only changes place, as Motion's `layout="position"`, keeping its size as it is. */
    readonly positionOnly?: boolean;
}

// #endregion

/**
 * Motion's `layout`, in Svelte: an element that changes place or size moves
 * there on a token's spring instead of jumping, its old frame measured before
 * Svelte updates the DOM and the difference played back on the compositor.
 * It moves for a change the component that makes it renders; make it during
 * that component's initialization.
 */
export class LayoutMotion {
    // #region Variables

    private readonly options: LayoutMotionOptions;
    private before: DOMRect | null;
    private running: Animation | null;

    // #endregion

    // #region Constructors

    /** Measures the element before each change `options.track` reads, and moves it from there after. */
    public constructor(options: LayoutMotionOptions) {
        this.options = options;
        this.before = null;
        this.running = null;
        $effect.pre(() => {
            options.track();
            this.measure();
        });
        $effect(() => {
            options.track();
            untrack(() => this.move());
        });
    }

    // #endregion

    // #region Actions - Moving

    /** Keeps the frame the element stands in before Svelte changes the DOM. */
    private measure(): void {
        const element = untrack(this.options.element);
        this.before = element?.isConnected ? element.getBoundingClientRect() : null;
    }

    /** Plays the element back from the frame it stood in to the one it stands in now. */
    private move(): void {
        const { options } = this;
        const element = options.element();
        const timing = options.timing();
        const from = this.before;
        this.before = null;
        this.running?.cancel();
        this.running = null;
        if (!element || !from || !timing || Timed.reducesMotion()) return;
        const to = element.getBoundingClientRect();
        // A move that also scales goes center to center; one that keeps its new size moves its top-left corner, as
        // Motion's `layout="position"` lays the old box out at the new size from where it began.
        const dx = options.positionOnly ? from.left - to.left : from.left + from.width / 2 - (to.left + to.width / 2);
        const dy = options.positionOnly ? from.top - to.top : from.top + from.height / 2 - (to.top + to.height / 2);
        const sx = options.positionOnly || !to.width ? 1 : from.width / to.width;
        const sy = options.positionOnly || !to.height ? 1 : from.height / to.height;
        if (Math.abs(dx) < 0.5 && Math.abs(dy) < 0.5 && Math.abs(sx - 1) < 0.005 && Math.abs(sy - 1) < 0.005) return;
        const { duration, delay, css } = Timed.of(timing);
        const running = element.animate(
            [
                { transform: `translate(${dx}px, ${dy}px) scale(${sx}, ${sy})` },
                { transform: "translate(0px, 0px) scale(1, 1)" },
            ],
            { duration, delay, easing: css, composite: "add" },
        );
        running.onfinish = (): void => this.finished();
        this.running = running;
    }

    /** Forgets the animation once it has run to its end. */
    private finished(): void {
        this.running = null;
    }

    // #endregion
}
