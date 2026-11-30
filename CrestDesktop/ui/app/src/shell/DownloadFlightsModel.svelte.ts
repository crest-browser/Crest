import { untrack } from "svelte";

import { type DownloadState, WindowChromeLabel } from "@crest/contracts";

import { Timed } from "../animation/Timed";
import type { FlightPath } from "./FlyingFileModel.svelte";

/** Reactive inputs supplied to the window's download feedback layer. */
export interface DownloadFlightsSource {
    readonly downloads: readonly DownloadState[];
    readonly profileId: string | null;
    readonly shows: boolean;
}

/** One active download feedback item, either flying along an arc or announcing as a toast. */
export interface DownloadFlight {
    readonly id: string;
    readonly path: FlightPath | null;
}

/**
 * Watches newly created downloads in the active window and dispatches either a
 * flying-file arc toward the Common Lists button or a "Download started" status
 * notice when the button is hidden or Reduce Motion is enabled.
 */
export class DownloadFlightsModel {
    // #region Static Variables

    /** `BrowserDownloadFeedbackEvent.maximumVisible`: at most this many flights at once. */
    private static readonly maximumVisible = 3;

    /** Slack before window open to accommodate clock skew between core and window. */
    private static readonly startedSlackMs = 2000;

    /** How long the fallback "Download started" status notice remains visible. */
    private static readonly noticeDurationMs = 2400;

    // #endregion

    // #region Variables

    private readonly source: DownloadFlightsSource;
    private readonly opened: number;
    private seen: Set<string> | null;

    /** The currently active flights and fallback notices. */
    public flights = $state.raw<readonly DownloadFlight[]>([]);

    /** A serialized id signature so the arrival effect reacts only when the download set changes. */
    private readonly ids = $derived.by(() => this.source.downloads.map((download) => download.id).join());

    /** Whether at least one active arrival falls back to the "Download started" notice. */
    public readonly announcing = $derived.by(() => this.flights.some((flight) => flight.path === null));

    /** The bottom offset placing the notice above the lists button when present. */
    public get bottom(): number {
        void this.source.downloads;
        void this.flights;
        return document.querySelector(".common-lists-button") ? 56 : 16;
    }

    /** The status notice label shown when a flight cannot run. */
    public get startedLabel(): string {
        return WindowChromeLabel.downloadStarted.text;
    }

    // #endregion

    // #region Constructors

    /** Begins watching download arrivals for `source`. */
    public constructor(source: DownloadFlightsSource) {
        this.source = source;
        // Only downloads created after the window opened trigger feedback.
        this.opened = Date.now();
        this.seen = null;

        $effect(() => this.observeArrivals());
        $effect(() => this.scheduleNoticeDismissal());
    }

    // #endregion

    // #region Actions - Flights

    /** Removes a completed flight once its flying icon lands. */
    public land(id: string): void {
        this.flights = this.flights.filter((flight) => flight.id !== id);
    }

    private observeArrivals(): void {
        void this.ids;
        untrack(() => {
            const downloads = this.source.downloads;
            const current = new Set(downloads.map((download) => download.id));
            const before = this.seen;
            this.seen = current;
            if (!before) return;
            const arrived = downloads.filter(
                (download) =>
                    !before.has(download.id) &&
                    download.profileId === this.source.profileId &&
                    download.createdAt.getTime() >= this.opened - DownloadFlightsModel.startedSlackMs,
            );
            if (arrived.length === 0 || !this.source.shows || !document.hasFocus()) return;
            this.flights = [
                ...this.flights,
                ...arrived.map((download) => ({ id: download.id, path: DownloadFlightsModel.pathFor() })),
            ].slice(-DownloadFlightsModel.maximumVisible);
        });
    }

    private scheduleNoticeDismissal(): (() => void) | void {
        if (!this.announcing) return;
        const timer = setTimeout(() => {
            this.flights = this.flights.filter((flight) => flight.path !== null);
        }, DownloadFlightsModel.noticeDurationMs);
        return () => clearTimeout(timer);
    }

    /** Computes a flight path from the focused card center to the Common Lists button, or null. */
    private static pathFor(): FlightPath | null {
        if (Timed.reducesMotion()) return null;
        const button = document.querySelector<HTMLElement>(".common-lists-button")?.getBoundingClientRect();
        const card = document
            .querySelector<HTMLElement>(".space-content-page.live .page-column.focused")
            ?.getBoundingClientRect();
        if (!button || !card || button.width === 0 || button.right < 0) return null;
        return {
            from: { x: card.left + card.width / 2, y: card.top + card.height / 2 },
            to: { x: button.left + button.width / 2, y: button.top + button.height / 2 },
            top: 0,
        };
    }

    // #endregion
}
