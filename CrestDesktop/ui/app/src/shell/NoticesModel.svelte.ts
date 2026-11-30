import { UnavailableFeatureNotice } from "@crest/contracts";
import { type CrestCore, ShellEngineNoticeKind, type ShellTransport } from "@crest/core-client";

import { presence, type Timing } from "../motion";
import { type NoticeEvent, type WindowNotice, WindowNotices } from "../WindowNotices";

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
export class NoticesModel {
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
    public fromTop(node: Element, timing: Timing): ReturnType<typeof presence> {
        const element = node as HTMLElement;
        const travel = element.offsetHeight + (element.parentElement?.offsetTop ?? 0) + element.offsetTop;
        return presence(node, { pose: { opacity: 0, y: -travel }, timing });
    }

    /** Listens to the notice source and, where present, the native shell. */
    private listen(): () => void {
        const stop = this.posted.subscribe((event) => this.receive(event));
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

    /** Shows a posted notice or puts away the notice addressed by a dismissal. */
    private receive(event: NoticeEvent): void {
        if ("shows" in event) {
            this.show(event.shows);
            return;
        }
        if (this.shown?.key === event.dismisses) this.shown = null;
    }

    /** Shows the notice with a new identity, allowing the previous one to leave. */
    private show(notice: WindowNotice): void {
        this.shown = { ...notice, id: ++this.next };
    }

    /** Keeps the current notice on screen long enough to read, as the Mac does. */
    private dismissAfterReading(): (() => void) | undefined {
        const shown = this.shown;
        if (!shown) return;
        const duration = Math.min(Math.max(1400, shown.message.length * 60), 6000);
        const timer = setTimeout(() => {
            if (this.shown?.id === shown.id) this.shown = null;
        }, duration);
        return () => clearTimeout(timer);
    }

    // #endregion
}
