import { CrestMonogramStyle, type CrestMonogramStyleVisitor, visitCrestMonogramStyle } from "@crest/contracts";

/**
 * Resolves each core `CrestMonogramStyle` to its Windows CSS font stack through
 * the generated visitor, matching the Mac's `.serif` and `.default` designs in
 * `BrowserSpaceCrestChargeGlyph`.
 */
export class CrestMonogramFont implements CrestMonogramStyleVisitor<string> {
    // #region Static Variables

    /** The shared monogram typeface visitor. */
    public static readonly shared = new CrestMonogramFont();

    // #endregion

    // #region Actions - Typefaces

    /** The CSS font-family for `style`, defaulting to serif when omitted. */
    public of(style: CrestMonogramStyle | null | undefined): string {
        return visitCrestMonogramStyle(style ?? CrestMonogramStyle.serif, this);
    }

    public serif(): string {
        return "Georgia, 'Times New Roman', serif";
    }

    public sans(): string {
        return "'Segoe UI Variable Text', 'Segoe UI', sans-serif";
    }

    // #endregion
}
