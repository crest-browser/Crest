import { motion } from "@crest/design";

import type { Timing } from "../../animation/MotionTypes";
import { Timed } from "../../animation/Timed";

/**
 * How fast the Space manager's cards slide in, as the Mac's
 * `BrowserSpaceManagerPace`: the share of their full length the person chose
 * (`spaceManagerOpenLength`), or the system's fade where motion is reduced.
 * The window's crossfade into the Space manager runs at every pace. Its
 * timings run as CSS transitions, which, unlike `Timed.transition`, still
 * fade where motion is reduced, as the Mac's `reducedMotionFade` does.
 */
export class SpaceBoardPace {
    // #region Variables

    /** The share of its full length the cards' slide takes, from 0, where they lie in place from the start, to 1. */
    public readonly length: number;

    public readonly reducesMotion: boolean;

    /** Whether the cards lie in place from the start, with no slide. */
    public get isInstant(): boolean {
        return !this.reducesMotion && this.length <= 0;
    }

    /** The crossfade between the window and the Space manager, a fade alone where motion is reduced. */
    public get crossfade(): Timing {
        return this.reducesMotion ? motion.reducedMotionFade : motion.spaceManagerCrossfade;
    }

    // #endregion

    // #region Constructors

    public constructor(length: number, reducesMotion: boolean) {
        this.length = length;
        this.reducesMotion = reducesMotion;
    }

    // #endregion

    // #region Actions - Timing

    /** The pace the person chose, as the device's appearance keeps it. */
    public static chosen(length: number): SpaceBoardPace {
        return new SpaceBoardPace(length, Timed.reducesMotion());
    }

    /**
     * `timing` at this pace, its delay too: the fade where motion is reduced,
     * and none where the cards lie in place from the start (SwiftUI's
     * `speed(1 / length)`).
     */
    public paced(timing: Timing): Timing | null {
        if (this.reducesMotion) return motion.reducedMotionFade;
        if (this.length <= 0) return null;
        if (this.length >= 1) return timing;
        const delay = (timing.delay ?? 0) * this.length;
        if ("type" in timing) return { ...timing, visualDuration: timing.visualDuration * this.length, delay };
        return { ...timing, duration: timing.duration * this.length, delay };
    }

    /** `timing` as CSS transitions of `properties`, or none for a change that jumps. */
    public static transition(properties: readonly string[], timing: Timing | null): string {
        if (!timing) return "none";
        const { duration, delay, css } = Timed.of(timing);
        return properties.map((property) => `${property} ${duration}ms ${css} ${delay}ms`).join(", ");
    }

    /** How long `timing` runs, its delay included, in milliseconds. */
    public static length(timing: Timing): number {
        const { duration, delay } = Timed.of(timing);
        return duration + delay;
    }

    // #endregion
}
