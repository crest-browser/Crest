import { MediaPlaybackState } from "@crest/contracts";

import { TabStatusMark } from "./TabStatusMark";
import type { TabStatusSource } from "./TabStatusSource";

/**
 * Something a tab's page is doing that the tab wears a mark for while it
 * lasts, as the Mac's `BrowserTabStatus`. Each status reads the page and
 * answers the mark it shows now, or none; `all` is the order a tab picks its
 * one badge from.
 */
export class TabStatus {
    // #region Static Variables

    /** Another page shows this tab. */
    public static readonly shared = new TabStatus((tab) => (tab.isShared ? TabStatusMark.shared : null));

    /** The tab's page shows another tab. */
    public static readonly sharing = new TabStatus((tab) => (tab.isSharing ? TabStatusMark.sharing : null));

    /** The page plays sound, heard or muted. An engine may still call muted playback audible, so muting decides first. */
    public static readonly audio = new TabStatus((tab) => {
        const session = tab.mediaSession;
        if (!session) return null;
        if (!session.muted) return session.audible ? TabStatusMark.playing : null;
        return session.audible || session.playback === MediaPlaybackState.Playing ? TabStatusMark.muted : null;
    });

    public static readonly all: readonly TabStatus[] = [TabStatus.shared, TabStatus.sharing, TabStatus.audio];

    // #endregion

    // #region Variables

    private readonly read: (tab: TabStatusSource) => TabStatusMark | null;

    // #endregion

    // #region Constructors

    private constructor(read: (tab: TabStatusSource) => TabStatusMark | null) {
        this.read = read;
    }

    // #endregion

    // #region Actions - Reading

    /** The marks the tab wears now, in the order of `all`. */
    public static marks(tab: TabStatusSource): readonly TabStatusMark[] {
        return TabStatus.all.flatMap((status) => status.read(tab) ?? []);
    }

    // #endregion
}
