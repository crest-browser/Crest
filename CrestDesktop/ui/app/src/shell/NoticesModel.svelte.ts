import { UnavailableFeatureNotice } from "@crest/contracts";
import { type CrestCore, ShellEngineNoticeKind, type ShellTransport } from "@crest/core-client";

import type { Timing } from "../animation/MotionTypes";
import { Presence } from "../animation/Presence";
import { type WindowNotice, WindowNotices, type WindowNoticeSink } from "../WindowNotices";

// #region Types

/** The core and the host that can send this window an engine notice. */
export interface NoticeLayerSource {
    readonly shell: Pick<ShellTransport, "onNotice" | "onUnavailable"> | null;
    readonly core: CrestCore;
}

/** A posted notice with the identity of this appearance on screen. */
type PresentedNotice = WindowNotice & { readonly id: number };

// #endregion

/**
 * The window's BrowserNoticeLayer. A new notice replaces the last one, which
 * leaves through its own dismissal transition.
 */
export class NoticesModel implements WindowNoticeSink {
    // #region Static Variables

    /** Shortest time a notice stays on screen, matching BrowserRootMetrics.noticeDuration. */
    private static readonly minimumDuration = 1400;

    /** Longest time a notice stays on screen, matching BrowserRootMetrics.noticeLongestDuration. */
    private static readonly longestDuration = 6000;

    /** Milliseconds per character of notice copy, matching BrowserNotice.duration. */
    private static readonly readingRate = 60;

    // #endregion

    // #region Variables

    /** The window's core and engine notice connection. */
    private readonly source: NoticeLayerSource;

    /** The document's notice source. */
    private readonly posted: WindowNotices;

    /** The current notice, if it hasn't been dismissed. */
    private shown = $state<PresentedNotice | null>(null);

    /** The identity to advance for the next appearance. */
    private next = 0;

    /** The keyed notice whose transitions the layer draws. */
    public readonly notices = $derived(this.shown ? [this.shown] : []);

    public get announcement(): string {
        const notice = this.shown;
        return notice && !notice.announcesFailure ? (notice.accessibilityLabel ?? notice.message) : "";
    }

    public get failure(): string {
        const notice = this.shown;
        return notice?.announcesFailure ? (notice.accessibilityLabel ?? notice.message) : "";
    }

    // #endregion

    // #region Constructors

    /** Hears notices over the window's lifetime and dismisses them after they've been read. */
    public constructor(source: NoticeLayerSource, posted: WindowNotices = WindowNotices.shared) {
        this.source = source;
        this.posted = posted;
        $effect(() => this.listen());
        $effect(() => this.dismissAfterReading());
    }

    // #endregion

    // #region Actions - Presentation

    /** Slides the notice in from above the area and back past its top edge on dismissal. */
    public fromTop(node: Element, timing: Timing): ReturnType<typeof Presence.transition> {
        const element = node as HTMLElement;
        const travel = element.offsetHeight + (element.parentElement?.offsetTop ?? 0) + element.offsetTop;
        return Presence.transition(node, { pose: { opacity: 0, y: -travel }, timing });
    }

    /** Listens to the notice source and, where present, the native shell. */
    private listen(): () => void {
        const stop = this.posted.subscribe(this);
        const transport = this.source.shell;
        if (!transport) return stop;
        transport.onNotice = (message, kind) =>
            this.show({ message, symbol: ShellEngineNoticeKind.named(kind).symbol });
        transport.onUnavailable = (feature) => void this.showUnavailable(feature);
        return () => {
            stop();
            transport.onNotice = undefined;
            transport.onUnavailable = undefined;
        };
    }

    /** Shows the core's answer for the feature number, including unknown features. */
    private async showUnavailable(feature: number): Promise<void> {
        const { notice } = await this.source.core.query(UnavailableFeatureNotice({ feature }));
        this.show({ message: notice.text, symbol: notice.symbol });
    }

    /** Puts away the notice when its key still matches. */
    public dismiss(key: string): void {
        if (this.shown?.key === key) this.shown = null;
    }

    /** Shows the notice with a new identity, allowing the previous one to leave. */
    public show(notice: WindowNotice): void {
        this.shown = { ...notice, id: ++this.next };
    }

    /** Keeps the current notice on screen long enough to read, and longest when it offers an action, as the Mac does. */
    private dismissAfterReading(): (() => void) | undefined {
        const shown = this.shown;
        if (!shown) return;
        const duration = this.durationOf(shown);
        const timer = setTimeout(() => {
            if (this.shown?.id === shown.id) this.shown = null;
        }, duration);
        return () => clearTimeout(timer);
    }

    private durationOf(notice: WindowNotice): number {
        if (notice.action) return NoticesModel.longestDuration;
        return Math.min(
            Math.max(NoticesModel.minimumDuration, notice.message.length * NoticesModel.readingRate),
            NoticesModel.longestDuration,
        );
    }

    // #endregion
}
