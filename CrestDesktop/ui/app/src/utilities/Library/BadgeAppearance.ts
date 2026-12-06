import type { BrandColor, SpaceTextTone } from "@crest/contracts";

import { BrandColorStyle } from "../../appearance/BrandColorStyle";

// #region Types

/** The ring round a badge: its frame's size, which overhangs the badge by `overhang` on every side, and its outline. */
export interface BadgeRing {
    readonly width: number;
    readonly height: number;
    readonly overhang: number;
    readonly outline: string;
}

// #endregion

/**
 * The colours of a notification badge and the ring of progress round it, as
 * the Mac's `BrowserUtilityNotificationBadge` and
 * `BrowserDownloadProgressOutline`: the badge in the Space's colour, its count
 * in the tone that reads over it, or in the danger tint; the ring 1.5 wide,
 * 1.5 out from the capsule, along the capsule's own outline from the middle
 * of its top edge round to the right, as a clock fills.
 */
export class BadgeAppearance {
    // #region Static Variables

    public static readonly hiddenPose = { scale: 0.4, opacity: 0 } as const;

    /** The width of the ring that shows the running downloads' progress. */
    public static readonly ringStroke = 1.5;

    /** The shortest arc a known progress draws, so a download that has just begun still shows one. */
    private static readonly minimumArc = 0.03;

    /** The room between the badge and its ring. */
    private static readonly ringGap = 1.5;

    private static readonly dangerBackground = "var(--danger)";
    private static readonly lightForeground = "white";
    private static readonly darkForeground = "black";

    // #endregion

    // #region Variables

    public readonly background: string;
    public readonly foreground: string;

    // #endregion

    // #region Constructors

    /** The badge over `accent`, its count in `tone`, the tone the core gives over that color, or in the danger tint. */
    public constructor(usesDangerTint: boolean, accent: BrandColor, tone: SpaceTextTone) {
        this.background = usesDangerTint ? BadgeAppearance.dangerBackground : BrandColorStyle.css(accent);
        this.foreground =
            usesDangerTint || tone.readsLight ? BadgeAppearance.lightForeground : BadgeAppearance.darkForeground;
    }

    // #endregion

    // #region Actions - Measuring

    /** The arc's length for `progress`, of a ring 100 long, no shorter than its least. */
    public static arc(progress: number): number {
        return Math.max(Math.min(progress, 1), BadgeAppearance.minimumArc) * 100;
    }

    /**
     * The ring round a `width` by `height` badge: its frame grown by the gap
     * and the stroke on every side, and the outline its line runs along, half
     * a stroke in from that frame, so its inner edge stands the gap out from
     * the capsule's; none before the badge has a size.
     */
    public static ring(width: number, height: number): BadgeRing | null {
        if (width <= 0 || height <= 0) return null;
        const overhang = BadgeAppearance.ringGap + BadgeAppearance.ringStroke;
        const frameWidth = width + 2 * overhang;
        const frameHeight = height + 2 * overhang;
        const inset = BadgeAppearance.ringStroke / 2;
        return {
            width: frameWidth,
            height: frameHeight,
            overhang,
            outline: BadgeAppearance.outline(inset, inset, frameWidth - 2 * inset, frameHeight - 2 * inset),
        };
    }

    /**
     * A capsule from `x`, `y`, `width` by `height`, drawn from the middle of
     * its top edge round to the right, as `BrowserDownloadProgressOutline`.
     */
    private static outline(x: number, y: number, width: number, height: number): string {
        const radius = Math.min(width, height) / 2;
        const right = x + width - radius;
        const left = x + radius;
        const bottom = y + height;
        const middle = x + width / 2;
        return [
            `M ${middle} ${y}`,
            `L ${right} ${y}`,
            `A ${radius} ${radius} 0 0 1 ${right} ${bottom}`,
            `L ${left} ${bottom}`,
            `A ${radius} ${radius} 0 0 1 ${left} ${y}`,
            "Z",
        ].join(" ");
    }

    // #endregion
}
