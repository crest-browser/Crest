import type { Spring } from "@crest/design";

import { PoseAnimation } from "./animation/PoseAnimation";
import { Presence } from "./animation/Presence";
import { Timed } from "./animation/Timed";

// Time from a settled input to the first native presentation transaction, in milliseconds.
// The web compositor starts its own spring after this handoff; commands keep taking input.
export const presentationPickup = {
    drawerShortcut: 65,
    pointer: 28,
    tabPreview: 65,
    palette: 65,
    dropdown: 125,
    peekShortcut: 28,
    peekPointer: 8,
} as const;

/**
 * Crest's motion in Svelte: the design tokens' springs and curves as
 * transitions for what comes and goes, and as timings for the animations the
 * compositor runs from keyframes or CSS transitions.
 *
 * A token is a spring, SwiftUI's duration and bounce, or a curve of a
 * duration in seconds, as `@crest/design`'s `motion` names them.
 */
export type Timing =
    | (Spring & { readonly delay?: number })
    | { readonly duration: number; readonly ease?: Ease; readonly delay?: number };

/** A curve by name, as the tokens name them, or a cubic Bézier's control points. */
export type Ease = "linear" | "easeIn" | "easeOut" | "easeInOut" | readonly [number, number, number, number];

/**
 * Where something stands when it is not yet there or has gone, as Motion's
 * `initial` and `exit` named it. Lengths are pixels, angles degrees; what a
 * pose leaves out stays as the element rests.
 */
export interface Pose {
    readonly opacity?: number;
    readonly x?: number;
    readonly y?: number;
    readonly scale?: number;
    readonly scaleX?: number;
    readonly scaleY?: number;
    readonly rotate?: number;
    readonly blur?: number;
}

export interface PresenceOptions {
    /** Where the element starts as it comes in, or ends as it goes. */
    readonly pose: Pose;
    readonly timing: Timing;
    /**
     * Takes a going element out of the layout as it starts to go, so what
     * stays moves into its place at once, as Motion's `popLayout` did. Its
     * offset parent must be positioned.
     */
    readonly pop?: boolean;
    /** Where its scale grows from, as CSS's `transform-origin`. */
    readonly origin?: string;
    /** The pose when the person asked for less motion; by default the pose's opacity alone. */
    readonly reduced?: Pose;
}

/** A token resolved for Svelte and for the compositor. */
export type { Timed };

/** A token's duration, delay and easing in the forms Svelte and the compositor take (`Timed.of`). */
export const timed = Timed.of;

/** A token as a CSS transition's duration, delay and easing, for `transition` on the property it moves. */
export const transitionStyle = Timed.transitionStyle;

/** Whether the person asked the system for less motion, followed by the expression that reads it. */
export const reducesMotion = Timed.reducesMotion;

/**
 * A Svelte transition between `pose` and where the element rests, for
 * `in:presence` and `out:presence` (`Presence`).
 */
export const presence = Presence.transition;

/** Animates an element from one pose to another on the compositor, answering the running animation (`PoseAnimation`). */
export const animatePose = PoseAnimation.play;
