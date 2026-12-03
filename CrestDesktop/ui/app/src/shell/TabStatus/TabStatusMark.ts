import { SidebarChromeLabel, SitePermission } from "@crest/contracts";
import { brand } from "@crest/design";

import { TabStatusAction } from "./TabStatusAction";

/**
 * What a tab wears for one status now, as the Mac's `BrowserTabStatusMark`:
 * its symbol and tint, what it says, what pressing it does, and whether it
 * fills the tab with bars that follow its sound or outlines it. Sound is
 * Crest's blue on a white glyph, as the engine marks it; sharing is Crest's
 * butter with an ink glyph, as the Mac's marks are, so it reads on either
 * appearance.
 */
export class TabStatusMark {
    // #region Static Variables

    /** The tints the marks' badges are filled with, and the glyph ink that reads on each. */
    private static readonly soundTint = "rgb(var(--crest-accent-light))";
    private static readonly soundInk = "rgb(255 255 255)";
    private static readonly sharingTint = `rgb(${brand.butter.join(" ")})`;
    private static readonly sharingInk = `rgb(${brand.ink.join(" ")})`;

    /** The page plays sound someone can hear. */
    public static readonly playing = new TabStatusMark({
        symbol: "speaker.wave.2.fill",
        tint: TabStatusMark.soundTint,
        foreground: TabStatusMark.soundInk,
        title: SidebarChromeLabel.playingAudio.text,
        action: TabStatusAction.mute,
        drawsEqualizer: true,
        outlines: false,
    });

    /** The page still plays, with its sound muted. */
    public static readonly muted = new TabStatusMark({
        symbol: "speaker.slash.fill",
        tint: TabStatusMark.soundTint,
        foreground: TabStatusMark.soundInk,
        title: SidebarChromeLabel.mutedAudio.text,
        action: TabStatusAction.unmute,
        drawsEqualizer: false,
        outlines: false,
    });

    /** Another page shows this tab. */
    public static readonly shared = new TabStatusMark({
        symbol: SitePermission.screenSharing.symbol,
        tint: TabStatusMark.sharingTint,
        foreground: TabStatusMark.sharingInk,
        title: SidebarChromeLabel.sharedTab.text,
        action: TabStatusAction.stopSharing,
        drawsEqualizer: false,
        outlines: true,
    });

    /** The tab's page shows another tab. */
    public static readonly sharing = new TabStatusMark({
        symbol: "rectangle.on.rectangle",
        tint: TabStatusMark.sharingTint,
        foreground: TabStatusMark.sharingInk,
        title: SidebarChromeLabel.sharingTab.text,
        action: TabStatusAction.stopSharing,
        drawsEqualizer: false,
        outlines: false,
    });

    // #endregion

    // #region Variables

    public readonly symbol: string;

    /** The colour the badge is filled with, so each kind of status reads at a glance, and the ink its glyph is drawn in. */
    public readonly tint: string;
    public readonly foreground: string;

    /** What the mark says the tab is doing: its tooltip, and what assistive technologies read. */
    public readonly title: string;

    /** What pressing the mark does. */
    public readonly action: TabStatusAction;

    /** Whether the mark fills the tab with bars that follow its sound, and whether it outlines the tab in its tint. */
    public readonly drawsEqualizer: boolean;
    public readonly outlines: boolean;

    // #endregion

    // #region Constructors

    private constructor(values: {
        symbol: string;
        tint: string;
        foreground: string;
        title: string;
        action: TabStatusAction;
        drawsEqualizer: boolean;
        outlines: boolean;
    }) {
        this.symbol = values.symbol;
        this.tint = values.tint;
        this.foreground = values.foreground;
        this.title = values.title;
        this.action = values.action;
        this.drawsEqualizer = values.drawsEqualizer;
        this.outlines = values.outlines;
    }

    // #endregion
}
