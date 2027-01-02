import { SvelteMap } from "svelte/reactivity";

import {
    ActivateMediaSession,
    type AudioSpectrumChanged,
    type BrandColor,
    EnginePresentationResponder,
    MediaPlayback,
    MediaPlaybackState,
    type MediaSessionChanged,
    MuteMediaSession,
    ObserveAudioSpectrum,
    type PageNavigationFailed,
    type PageNavigationStarted,
    type PageRendererGone,
    type PageState,
    type PageThemeChanged,
    type PageViewClosed,
    ReportMediaSession,
} from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

// #region Types

/** The engine's audio state for the document, even if it offers no transport controls. */
export interface PageAudio {
    readonly document: string;
    readonly playback: MediaPlaybackState;
    readonly audible: boolean;
    readonly muted: boolean;
}

interface DocumentAudio extends PageAudio {
    readonly artwork: Uint8Array | null;
}

/** Hears the engine's measure of a page's sound, a level from 0 to 255 per band, lowest first. */
export type SpectrumListener = (bands: Uint8Array) => void;

// #endregion

/** Like BrowserMediaSessionPageCoordinator on Mac, the shell keeps artwork local and follows the core’s document. */
export class PageMediaSessions extends EnginePresentationResponder<CrestCore> {
    // #region Static Variables

    /** The media sessions of the window's pages. */
    public static readonly shared = new PageMediaSessions();

    /** The longest committed address the Mac's decoder accepts. */
    private static readonly maximumLocationLength = 4096;

    /** How each playback the engine reports reads as the core's playback state. */
    private static readonly playbackStates: Readonly<Record<MediaPlayback, MediaPlaybackState>> = {
        [MediaPlayback.None]: MediaPlaybackState.None,
        [MediaPlayback.Playing]: MediaPlaybackState.Playing,
        [MediaPlayback.Paused]: MediaPlaybackState.Paused,
    };

    // #endregion

    // #region Variables

    private readonly audioStates = new SvelteMap<string, DocumentAudio>();
    private readonly themes = new SvelteMap<string, BrandColor | null>();
    private readonly documents = new Map<
        string,
        { document: string; location: string | null; loading: boolean; sequence: bigint }
    >();
    private readonly spectrumListeners = new Map<string, Set<SpectrumListener>>();

    // #endregion

    // #region Actions - Reading

    public artwork(pageId: string, document: string): Uint8Array | null {
        const audio = this.audioStates.get(pageId);
        return audio?.document === document ? audio.artwork : null;
    }

    /** The state the tab badge reads, independent of Now Playing's transport controls. */
    public audio(pageId: string): PageAudio | null {
        return this.audioStates.get(pageId) ?? null;
    }

    /** The colour the page's document declared for itself, or null. */
    public theme(pageId: string | null): BrandColor | null {
        return pageId ? (this.themes.get(pageId) ?? null) : null;
    }

    // #endregion

    // #region Actions - Page

    /** Mutes or unmutes the sound the page plays while its session is still the document's. */
    public setMuted(core: CrestCore, pageId: string, muted: boolean, document = this.audio(pageId)?.document): void {
        if (!document || core.state.pages.get(pageId)?.mediaDocument !== document) return;
        void core.request(MuteMediaSession({ pageId, document, muted })).catch(() => false);
    }

    /**
     * Hears the engine's measure of the page's sound until the answer is
     * called. The first listener asks the engine to measure and the last one
     * gone asks it to stop, so a page nobody shows bars for costs nothing.
     */
    public listen(core: CrestCore, pageId: string, listener: SpectrumListener): () => void {
        const listeners = this.spectrumListeners.get(pageId) ?? new Set<SpectrumListener>();
        this.spectrumListeners.set(pageId, listeners);
        listeners.add(listener);
        if (listeners.size === 1)
            void core.request(ObserveAudioSpectrum({ pageId, observed: true })).catch(() => false);
        return () => {
            if (!listeners.delete(listener) || listeners.size > 0) return;
            this.spectrumListeners.delete(pageId);
            void core.request(ObserveAudioSpectrum({ pageId, observed: false })).catch(() => false);
        };
    }

    /** Every window activates the same core-issued identity for a shared engine page. */
    public follow(core: CrestCore, workspaceId: string, pages: readonly PageState[]): void {
        const live = new Set<string>();
        for (const page of pages) {
            live.add(page.id);
            if (page.workspaceId !== workspaceId) continue;
            const document = page.mediaDocument;
            const { url: location, isLoading: loading } = page.live;
            const issued = this.documents.get(page.id);
            if (issued && issued.document === document) {
                // As on Mac, ask again after a same-document move or a completed load.
                const refresh = issued.location !== location || (issued.loading && !loading);
                issued.loading = loading;
                issued.location = location;
                if (!refresh) continue;
            } else {
                this.invalidate(page.id);
                if (!document) continue;
                this.documents.set(page.id, { document, location, loading, sequence: 0n });
            }
            void core.request(ActivateMediaSession({ pageId: page.id, document })).catch(() => false);
        }
        for (const pageId of this.documents.keys()) if (!live.has(pageId)) this.forget(pageId);
        for (const pageId of this.themes.keys()) if (!live.has(pageId)) this.forget(pageId);
    }

    // #endregion

    // #region Actions - Engine reports

    public override pageNavigationStarted(report: PageNavigationStarted): void {
        this.themes.delete(report.pageId);
    }

    public override pageNavigationFailed(report: PageNavigationFailed): void {
        this.invalidate(report.pageId);
    }

    public override pageRendererGone(report: PageRendererGone): void {
        this.invalidate(report.pageId);
    }

    public override pageViewClosed(report: PageViewClosed): void {
        this.forget(report.pageId);
    }

    public override pageThemeChanged(report: PageThemeChanged): void {
        this.themes.set(report.pageId, report.color);
    }

    public override audioSpectrumChanged(report: AudioSpectrumChanged): void {
        for (const listener of this.spectrumListeners.get(report.pageId) ?? []) listener(report.bands);
    }

    public override mediaSessionChanged(report: MediaSessionChanged, core: CrestCore): void {
        const { pageId, document, location, sequence, active, title, artist, album, audible, muted, actions, artwork } =
            report;
        const issued = this.documents.get(pageId);
        const page = core.state.pages.get(pageId);
        if (
            !issued ||
            issued.document !== document ||
            sequence <= issued.sequence ||
            page?.mediaDocument !== document ||
            page.live.url !== location ||
            location.length > PageMediaSessions.maximumLocationLength
        )
            return;
        issued.sequence = sequence;
        const playback = PageMediaSessions.playbackStates[report.playback];
        if (active || audible || muted) this.audioStates.set(pageId, { document, playback, audible, muted, artwork });
        else this.audioStates.delete(pageId);
        void core.sendQuietly(
            ReportMediaSession({
                pageId,
                document,
                sequence,
                location,
                active,
                title,
                artist,
                album,
                playback,
                audible,
                muted,
                actions,
            }),
        );
    }

    private invalidate(pageId: string): void {
        this.documents.delete(pageId);
        this.audioStates.delete(pageId);
    }

    private forget(pageId: string): void {
        this.invalidate(pageId);
        this.themes.delete(pageId);
        this.spectrumListeners.delete(pageId);
    }

    // #endregion
}
