import { DefaultMotion } from "./DefaultMotion";

export type { MotionDefaultsOptions } from "./DefaultMotion";

/** Motion's default opacity fade timing, re-exported for prompt views outside this sweep. */
export const motionFade = DefaultMotion.fadeTiming;

/** Motion's default Svelte transition, re-exported for prompt views outside this sweep. */
export const motionDefaults = DefaultMotion.transition;
