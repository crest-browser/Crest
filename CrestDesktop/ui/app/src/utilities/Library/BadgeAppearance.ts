import type { BrandColor, SpaceTextTone } from "@crest/contracts";

// #region Types

/** Where the progress ring lies inside a badge: its inset from every edge, its size and its corner. */
export interface BadgeRing {
    readonly inset: number;
    readonly width: number;
    readonly height: number;
    readonly radius: number;
}

// #endregion

import { BrandColorStyle } from "../../appearance/BrandColorStyle";

/**
 * Resolves the background, foreground and ring dash lengths of a utility
 * notification badge, matching the Mac's `BrowserUtilityNotificationBadge`.
 */
export class BadgeAppearance {
    // #region Static Variables

    public static readonly hiddenPose = { scale: 0.4, opacity: 0 } as const;

    /** The progress ring's stroke, until the Mac settles its look. */
    public static readonly ringStroke = 1.5;

    private static readonly dangerBackground = "var(--danger)";
    private static readonly lightForeground = "white";
    private static readonly darkForeground = "black";

    // #endregion

    // #region Variables

    public readonly background: string;
    public readonly foreground: string;
    public readonly progressDash: string | null;

    // #endregion

    // #region Constructors

    /** The badge over `accent`, its count in `tone`, the tone the core gives over that color, or in the danger tint. */
    public constructor(usesDangerTint: boolean, accent: BrandColor, tone: SpaceTextTone, progress: number | null) {
        this.background = usesDangerTint ? BadgeAppearance.dangerBackground : BrandColorStyle.css(accent);
        this.foreground =
            usesDangerTint || tone.readsLight ? BadgeAppearance.lightForeground : BadgeAppearance.darkForeground;
        this.progressDash = progress !== null ? `${Math.max(Math.min(progress, 1), 0.04) * 100} 100` : null;
    }

    // #endregion

    // #region Actions - Measuring

    /**
     * The ring inside a `width` by `height` capsule, its line half a stroke
     * in so its outer edge meets the badge's, and its corner the capsule's
     * less that inset, so the two stay concentric; none before the badge has
     * a size.
     */
    public static ring(width: number, height: number): BadgeRing | null {
        if (width <= 0 || height <= 0) return null;
        const inset = BadgeAppearance.ringStroke / 2;
        return {
            inset,
            width: width - 2 * inset,
            height: height - 2 * inset,
            radius: Math.max(0, height / 2 - inset),
        };
    }

    // #endregion
}
