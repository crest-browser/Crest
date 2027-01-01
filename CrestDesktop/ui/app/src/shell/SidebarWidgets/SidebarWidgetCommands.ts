import {
    HideMediaSession,
    MediaSessionAction,
    type MediaSessionState,
    type NowPlayingWidgetCard,
    PerformMediaAction,
    ShowTab,
    type SidebarWidgetAction,
    type SidebarWidgetActionVisitor,
    visitSidebarWidgetAction,
} from "@crest/contracts";

import type { Session } from "../../Session";
import { SpaceAccess } from "../../spaces/SpaceAccess";
import { ReleasePages } from "../../updates/ReleasePages";
import { SoftwareUpdates } from "../../updates/SoftwareUpdates.svelte";
import { PageMediaSessions } from "../TabStatus/PageMediaSessions.svelte";

/** Performs the offers of BrowserSidebarWidgetAction on the resident page or updater. */
export class SidebarWidgetCommands implements SidebarWidgetActionVisitor<void> {
    // #region Variables

    private readonly session: Session;
    private readonly media: NowPlayingWidgetCard | null;
    private readonly sessions = PageMediaSessions.shared;
    private readonly updates = SoftwareUpdates.shared;

    // #endregion

    // #region Constructors

    public constructor(session: Session, media: NowPlayingWidgetCard | null) {
        this.session = session;
        this.media = media;
    }

    // #endregion

    // #region Actions - Card

    public perform(action: SidebarWidgetAction): void {
        visitSidebarWidgetAction(action, this);
    }

    public showTab(): void {
        void this.activate();
    }

    private async activate(): Promise<void> {
        const { session, media } = this;
        if (!media) return;
        const page = session.state.pages.get(media.pageId);
        if (!page?.tabId || page.workspaceId !== session.workspaceId) return;
        const space = session.state.workspaces.get(page.workspaceId)?.spaces.get(page.spaceId);
        if (!space || !(await SpaceAccess.shared.unlockSpace(session, space))) return;
        if (!SidebarWidgetCommands.current(session, media) || session.closing.current) return;
        await session.core.sendQuietly(ShowTab({ windowId: session.windowId, spaceId: space.id, tabId: page.tabId }));
    }

    public hideNowPlaying(): void {
        if (!this.media) return;
        const { pageId, document } = this.media;
        void this.session.core.sendQuietly(HideMediaSession({ pageId, document }));
    }

    public static current(session: Session, media: NowPlayingWidgetCard): MediaSessionState | undefined {
        const { state, workspaceId } = session;
        const page = state.pages.get(media.pageId);
        if (page?.workspaceId !== workspaceId || page.mediaDocument !== media.document) return;
        const entry = state.mediaSessions.get(media.pageId);
        return entry?.document === media.document && !entry.isHidden ? entry : undefined;
    }

    public mute(): void {
        this.setMuted(true);
    }

    public unmute(): void {
        this.setMuted(false);
    }

    private setMuted(muted: boolean): void {
        const { media } = this;
        if (media && SidebarWidgetCommands.current(this.session, media))
            this.sessions.setMuted(this.session.core, media.pageId, muted, media.document);
    }

    public play(): void {
        this.transport(MediaSessionAction.Play);
    }

    public pause(): void {
        this.transport(MediaSessionAction.Pause);
    }

    public previousTrack(): void {
        this.transport(MediaSessionAction.PreviousTrack);
    }

    public nextTrack(): void {
        this.transport(MediaSessionAction.NextTrack);
    }

    private transport(action: MediaSessionAction): void {
        const { media, session } = this;
        if (!media || !SidebarWidgetCommands.current(session, media)?.actions.includes(action)) return;
        const { pageId, document } = media;
        void session.core.request(PerformMediaAction({ pageId, document, action })).catch(() => false);
    }

    public hideUpdate(): void {
        this.updates.hideWidget();
    }

    public openReleaseNotes(): void {
        void new ReleasePages(this.session).openOffered();
    }

    public skipUpdate(): void {
        this.updates.skip();
    }

    public downloadUpdate(): void {
        void this.updates.install();
    }

    public dismissUpdate(): void {
        this.updates.dismiss();
    }

    // This updater asks no permission, installs as it downloads and lists no
    // release of the website alone, so its cards never offer the rest.

    public declineAutomaticChecks(): void {}

    public checkAutomatically(): void {}

    public viewRelease(): void {}

    public cancelUpdate(): void {}

    public restartToUpdate(): void {}

    public retryInstallation(): void {}

    // #endregion
}
