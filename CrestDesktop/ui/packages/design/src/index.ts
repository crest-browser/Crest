/**
 * What the desktop interface derives from the core's design tokens. Sizes,
 * colors and opacities are read from the generated sets in `@crest/contracts`,
 * so every value lives once in `CrestCore`.
 */

import { DesignTokens } from "./DesignTokens";

const tokens = DesignTokens.shared;

/** Baseline optical size and weight for desktop symbols. */
export const glyphs = tokens.glyphs;

/** `CrestMotion`'s starting scale for a surface that grows into view. */
export const entranceScale = tokens.entranceScale;

/** `CrestMotion` springs and timing curves shared with the native interface. */
export const motion = tokens.motion;

export { DesignColor } from "./DesignColor";
export { DesignStylesheet } from "./DesignStylesheet";
export { type Spring, type SpringCurve, SpringMotion } from "./SpringMotion";
