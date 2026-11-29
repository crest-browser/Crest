import type { BrandColor } from "@crest/contracts";

import { css, type ForegroundTone, toneOver } from "../../branding";

/**
 * Resolves the background, foreground and ring dash lengths of a utility
 * notification badge, matching the Mac's `BrowserUtilityNotificationBadge`.
 */
export class BadgeAppearance {
    // #region Static Variables

    public static readonly hiddenPose = { scale: 0.4, opacity: 0 } as const;

    private static readonly dangerBackground = "var(--danger)";
    private static readonly foregroundByTone: Readonly<Record<ForegroundTone, string>> = {
        light: "white",
        dark: "black",
    };

    // #endregion

    // #region Variables

    public readonly background: string;
    public readonly foreground: string;
    public readonly progressDash: string | null;

    // #endregion

    // #region Constructors

    public constructor(usesDangerTint: boolean, accent: BrandColor, progress: number | null) {
        this.background = usesDangerTint ? BadgeAppearance.dangerBackground : css(accent);
        this.foreground = usesDangerTint ? "white" : BadgeAppearance.foregroundByTone[toneOver(accent)];
        this.progressDash = progress !== null ? `${Math.max(Math.min(progress, 1), 0.04) * 100} 100` : null;
    }

    // #endregion
}
