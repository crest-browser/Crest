import type { BrandColor } from "@crest/contracts";

import type { Session } from "../../Session";
import { type PageAudio, PageMediaSessions, type SpectrumListener } from "./PageMediaSessions.svelte";
import { PageTabSharing } from "./PageTabSharing.svelte";

/**
 * One tab's page as its status marks read it and act on it, as the Mac's
 * `BrowserTabStatusSource`: its media session, the tab sharing it takes part
 * in and its declared colour, read live each time, so a mark follows the
 * page as it changes.
 */
export class TabStatusSource {
    // #region Variables

    private readonly session: Session;
    private readonly pageId: string;

    /** Whether and how the tab's page is playing sound. */
    public get audio(): PageAudio | null {
        return PageMediaSessions.shared.audio(this.pageId);
    }

    /** Whether another page shares the tab's page. */
    public get isShared(): boolean {
        return PageTabSharing.shared.isShared(this.session, this.pageId);
    }

    /** Whether the tab's page shares another tab. */
    public get isSharing(): boolean {
        return PageTabSharing.shared.isSharing(this.session, this.pageId);
    }

    /** The colour the tab's page declares for itself. */
    public get siteTheme(): BrandColor | null {
        return PageMediaSessions.shared.theme(this.pageId);
    }

    // #endregion

    // #region Constructors

    /** The page `pageId` of the window `session` follows. */
    public constructor(session: Session, pageId: string) {
        this.session = session;
        this.pageId = pageId;
    }

    // #endregion

    // #region Actions - Page

    /** Mutes or unmutes the sound the tab's page plays. */
    public setMuted(muted: boolean): void {
        PageMediaSessions.shared.setMuted(this.session.core, this.pageId, muted);
    }

    /** Stops every tab sharing the tab's page takes part in. */
    public stopSharing(): void {
        PageTabSharing.shared.stop(this.session.core, this.pageId);
    }

    /** Hears the engine's measure of the page's sound until the answer is called. */
    public listen(listener: SpectrumListener): () => void {
        return PageMediaSessions.shared.listen(this.session.core, this.pageId, listener);
    }

    // #endregion
}
