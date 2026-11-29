import { type BrandColor, SpaceTextTone } from "@crest/contracts";

/**
 * The tone text reads in over one color, as the Mac's
 * `browserReadableForeground(over:)` picks it by APCA contrast, for the fills
 * the Space editor draws of its draft (`drawnFill`) until it edits through the
 * core, whose drawn fills carry this tone for every saved look.
 */
export class DraftTone {
    // #region Static Variables

    /** Luminance below which APCA lifts a dark color's, so near-blacks don't read as darker than they look. */
    private static readonly blackThreshold = 0.022;
    private static readonly blackClamp = 1.414;
    /** Luminances closer than this read as no contrast at all. */
    private static readonly sameLuminance = 0.0005;
    private static readonly scale = 1.14;
    private static readonly offset = 0.027;
    /** Contrast weaker than this reads as none. */
    private static readonly floor = 0.1;

    // #endregion

    // #region Actions - Tones

    /** The tone that reads best over `color`: light text over it unless dark text reads more clearly. */
    public static over(color: BrandColor): SpaceTextTone {
        const background = DraftTone.luminance(color.red, color.green, color.blue);
        const light = DraftTone.contrast(DraftTone.luminance(1, 1, 1), background);
        const dark = DraftTone.contrast(DraftTone.luminance(0, 0, 0), background);
        return light >= dark ? SpaceTextTone.light : SpaceTextTone.dark;
    }

    /** APCA's screen luminance of a color. */
    private static luminance(red: number, green: number, blue: number): number {
        const luminance = 0.2126729 * red ** 2.4 + 0.7151522 * green ** 2.4 + 0.072175 * blue ** 2.4;
        return luminance < DraftTone.blackThreshold
            ? luminance + (DraftTone.blackThreshold - luminance) ** DraftTone.blackClamp
            : luminance;
    }

    /** APCA's lightness contrast of text over a background, as a magnitude. */
    private static contrast(text: number, background: number): number {
        if (Math.abs(background - text) < DraftTone.sameLuminance) return 0;
        if (background > text) {
            const contrast = (background ** 0.56 - text ** 0.57) * DraftTone.scale;
            return contrast < DraftTone.floor ? 0 : (contrast - DraftTone.offset) * 100;
        }
        const contrast = (background ** 0.65 - text ** 0.62) * DraftTone.scale;
        return contrast > -DraftTone.floor ? 0 : -(contrast + DraftTone.offset) * 100;
    }

    // #endregion
}
