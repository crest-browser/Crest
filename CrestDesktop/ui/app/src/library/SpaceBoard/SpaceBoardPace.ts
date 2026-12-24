import { motion } from "@crest/design";

import type { Timing } from "../../animation/MotionTypes";
import { Timed } from "../../animation/Timed";

/**
 * How fast the Space manager comes and goes, as the Mac's
 * `BrowserSpaceManagerPace`: its cards' slide and the window's crossfade into
 * it alike take the share of their full length the person chose
 * (`spaceManagerOpenLength`), none at all at the quickest, or the system's
 * fade where motion is reduced. Its timings run as CSS transitions, which,
 * unlike `Timed.transition`, still fade where motion is reduced, as the Mac's
 * `reducedMotionFade` does.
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

    /**
     * The crossfade between the window and the Space manager at this pace: a
     * fade alone where motion is reduced, and none at the quickest, where the
     * Space manager comes and goes at once.
     */
    public get crossfade(): Timing | null {
        return this.paced(motion.spaceManagerCrossfade);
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

    /** `timing` for what changes place or size, or null where motion is reduced and it takes its new one at once. */
    public travel(timing: Timing): Timing | null {
        return this.reducesMotion ? null : timing;
    }

    /** `timing` as CSS transitions of `properties`, or none for a change that jumps. */
    public static transition(properties: readonly string[], timing: Timing | null): string {
        if (!timing) return "none";
        const { duration, delay, css } = Timed.of(timing);
        return properties.map((property) => `${property} ${duration}ms ${css} ${delay}ms`).join(", ");
    }

    /** How long `timing` runs, its delay included, in milliseconds: none for a change that jumps. */
    public static length(timing: Timing | null): number {
        if (!timing) return 0;
        const { duration, delay } = Timed.of(timing);
        return duration + delay;
    }

    // #endregion
}
