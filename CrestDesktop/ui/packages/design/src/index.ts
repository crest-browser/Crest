/**
 * Crest's design tokens for the desktop interface, read from the core's
 * generated contracts (`@crest/contracts`) so every value lives once in
 * `CrestCore`.
 */

import { DesignStylesheet } from "./DesignStylesheet";
import { DesignTokens } from "./DesignTokens";
import { type Spring, SpringMotion } from "./SpringMotion";

const tokens = new DesignTokens();
const stylesheet = new DesignStylesheet(tokens);

/** `CrestRadius`: from a compact control to the rounded band of a large brand surface. */
export const radius = tokens.radius;

/** `CrestSpacing`. */
export const spacing = tokens.spacing;

/** `CrestOpacity`. */
export const opacity = tokens.opacity;

/** `CrestLayout`. */
export const layout = tokens.layout;

/**
 * `CrestBrandPalette`, as RGB: cream, paper and ink for grounds and text,
 * Crest blue for anything a person can press or select, and butter, coral
 * and sky, the three paper banners of the mark, kept for the mark, crests,
 * gradients and marketing, never for actions.
 */
export const brand = tokens.brand;

/**
 * `CrestBrandTheme`: the brand's roles in each scheme, as RGB. Cream and paper
 * become cinder and charcoal in dark mode, and Crest blue is lifted so it stays
 * readable without reading as another color.
 */
export const brandTheme = tokens.brandTheme;

/** `CrestColor`'s status tones, light and dark, each 4.5:1 or more as text on Crest's surfaces. */
export const status = tokens.status;

/** `CrestTypography` uses the platform text face for body copy and bundled Allo for display roles. */
export const typography = tokens.typography;

/** `CrestMotion`'s starting scale for a surface that grows into view. */
export const entranceScale = tokens.entranceScale;

/** `BrowserSidebarSlide` scales every sidebar phase by the chosen reveal length (160 ms by default). */
export const sidebarSlideDefault = tokens.sidebarSlideDefault;

/** `CrestMotion` springs and timing curves shared with the native interface. */
export const motion = tokens.motion;

/** Bound alias to `SpringMotion.easing` for existing `@crest/design` importers. */
export const springEasing = SpringMotion.easing;

/** Bound alias to `SpringMotion.curve` for existing `@crest/design` importers. */
export const springCurve = SpringMotion.curve;

/** Bound alias to `DesignStylesheet.variables` for existing `@crest/design` importers. */
export const cssVariables = stylesheet.variables.bind(stylesheet);

export type { Spring };
