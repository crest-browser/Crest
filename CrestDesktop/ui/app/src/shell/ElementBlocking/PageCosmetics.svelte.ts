import { untrack } from "svelte";
import { SvelteMap } from "svelte/reactivity";

import {
    AddContentScript,
    BlockElement,
    ContentBridge,
    ContentBridgeSource,
    type ContentMessagePosted,
    type CosmeticFilters,
    DocumentCosmetics,
    EnginePresentationResponder,
    EvaluateContentScript,
    type PageNavigationCommitted,
    type PageRendererGone,
    type PageResource,
    PageResourceKind,
    type PageViewClosed,
} from "@crest/contracts";
import { brandTheme } from "@crest/design";

import type { Session } from "../../Session";
import { ElementPicker, type ElementPickerReport } from "./ElementPicker.svelte";

// #region Types

/** The pages a window shows, whose documents its cosmetic bridge runs in. */
export interface CosmeticPages {
    readonly livePageIds: ReadonlySet<string>;
}

/** A resource a document reports loading. */
interface ReportedResource {
    readonly kind?: string;
    readonly url?: string;
}

/** One message from a document's cosmetic bridge. */
interface CosmeticMessage {
    readonly url?: string;
    readonly first?: boolean;
    readonly picker?: ElementPickerReport;
    readonly block?: string;
    readonly classes?: readonly string[];
    readonly ids?: readonly string[];
    readonly resources?: readonly ReportedResource[];
}

// #endregion

/**
 * The core's cosmetic bridge in the pages a window shows, as the Mac's
 * `BrowserCosmeticFilterSession` runs it: each document asks, as it starts
 * and as its elements appear, what it hides beyond what the engine blocks
 * (`DocumentCosmetics`), and the answer goes back to the document that
 * asked. It runs the element picker in a page's top document for the
 * picker's bar, and keeps what the person blocks with it as a rule of their
 * own filters (`BlockElement`). The engine installs the bridge in the page's
 * documents when the window first shows it and in the documents it loads later.
 */
export class PageCosmetics extends EnginePresentationResponder {
    // #region Static Variables

    /** Each window's bridge, by the session it is open over. */
    private static readonly windows = new WeakMap<Session, PageCosmetics>();

    private static readonly firstRetryDelay = 250;
    private static readonly maximumRetryDelay = 4_000;

    /** The scheme a page's site has where filters apply. */
    private static readonly webAddress = /^https?:/i;

    /** Applies an answer, `answer`, in the document that asked. */
    private static readonly applyScript = "globalThis.__crestCosmetics?.apply(answer); return true;";

    /** Starts the picker in the top document with `options`, answering whether it started. */
    private static readonly pickScript = "return globalThis.__crestCosmetics?.pick(options) ?? false;";

    // #endregion

    // #region Variables

    private readonly session: Session;
    /** The bridge's script, once the core has given it. */
    private script: Promise<string | null> | null = null;
    /** A registration attempt, successful or pending, for each retained engine page. */
    private readonly attached = new Map<string, AbortController>();
    private shown: ReadonlySet<string> = new Set();
    /** Each page's top document, where its picker runs. */
    private readonly mainFrames = new Map<string, string>();
    /** Each page's element picker, once its top document has reported. */
    private readonly pickers = new SvelteMap<string, ElementPicker>();

    // #endregion

    // #region Constructors

    /** Runs the bridge in the pages `pages` shows in the window open over `session`. */
    public constructor(session: Session, pages: CosmeticPages) {
        super();
        this.session = session;
        PageCosmetics.windows.set(session, this);
        $effect(() => {
            const shell = session.shell;
            const shown = pages.livePageIds;
            const opened = new Set(
                [...session.state.pages.values()]
                    .filter((page) => page.workspaceId === session.workspaceId && page.phase.holdsEnginePage)
                    .map((page) => page.id),
            );
            if (shell) untrack(() => this.follow(shown, opened));
        });
        $effect(() => () => {
            for (const picker of this.pickers.values()) if (picker.active) picker.cancel();
            for (const pageId of this.attached.keys()) this.forget(pageId);
            PageCosmetics.windows.delete(session);
        });
    }

    // #endregion

    // #region Actions - Lookup

    /** The bridge of the window open over `session`, once that window is built. */
    public static of(session: Session): PageCosmetics | undefined {
        return PageCosmetics.windows.get(session);
    }

    /** The picker running in the page `pageId` names, or null while none runs there. */
    public picker(pageId: string | null): ElementPicker | null {
        const picker = pageId ? this.pickers.get(pageId) : undefined;
        return picker?.active ? picker : null;
    }

    // #endregion

    // #region Actions - Pages

    /** Retains a page's registration and frames while the engine keeps it. */
    private follow(shown: ReadonlySet<string>, opened: ReadonlySet<string>): void {
        for (const pageId of this.attached.keys()) {
            if (!opened.has(pageId)) this.forget(pageId);
            const picker = this.pickers.get(pageId);
            if (this.shown.has(pageId) && !shown.has(pageId) && picker?.active) picker.cancel();
        }
        this.shown = shown;
        for (const pageId of shown) {
            if (this.attached.has(pageId)) continue;
            const attachment = new AbortController();
            this.attached.set(pageId, attachment);
            void this.attach(pageId, attachment.signal, PageCosmetics.firstRetryDelay);
        }
    }

    private async attach(pageId: string, signal: AbortSignal, delay: number): Promise<void> {
        const { core } = this.session;
        const source = await this.source();
        if (signal.aborted) return;
        const added = source
            ? await core.request(AddContentScript({ pageId, source, mainFrameOnly: false }), signal).catch(() => false)
            : false;
        if (added || signal.aborted) return;
        const stop = (): void => clearTimeout(timer);
        const timer = setTimeout(() => {
            signal.removeEventListener("abort", stop);
            if (!signal.aborted) void this.attach(pageId, signal, Math.min(PageCosmetics.maximumRetryDelay, delay * 2));
        }, delay);
        signal.addEventListener("abort", stop, { once: true });
    }

    private forget(pageId: string): void {
        this.attached.get(pageId)?.abort();
        this.attached.delete(pageId);
        this.mainFrames.delete(pageId);
        this.pickers.delete(pageId);
    }

    public override pageViewClosed(report: PageViewClosed): void {
        this.forget(report.pageId);
    }

    private source(): Promise<string | null> {
        return (this.script ??= this.loadSource());
    }

    private async loadSource(): Promise<string | null> {
        const source = await this.requestSource();
        if (!source) this.script = null;
        return source;
    }

    private async requestSource(): Promise<string | null> {
        const script = await this.session.core
            .query(ContentBridgeSource({ bridge: ContentBridge.cosmeticFilter, includeTestingHooks: false }))
            .catch(() => null);
        return script?.source || null;
    }

    // #endregion

    // #region Actions - Picker

    /**
     * Starts the element picker in the top document of the page `pageId`
     * names, outlining what the person points at in Crest's accent, as the
     * Mac's `pickElementToBlock` does, starting on the element the person
     * last right-clicked there when `fromContextMenu`. It can't start before
     * the document's bridge is installed.
     */
    public pick(pageId: string, fromContextMenu: boolean): void {
        if (!this.shown.has(pageId)) return;
        // A new interface can take over a page whose bridge is already running.
        const frameId = this.mainFrames.get(pageId) ?? "main";
        const [red, green, blue] = brandTheme.accent.light;
        const options = { accent: `rgb(${red} ${green} ${blue})`, fromContextMenu };
        void this.evaluate(pageId, frameId, `const options = ${JSON.stringify(options)};\n${PageCosmetics.pickScript}`);
    }

    /** A new top document has no picker running. */
    public override pageNavigationCommitted(presentation: PageNavigationCommitted): void {
        this.pickers.get(presentation.pageId)?.end();
    }

    public override pageRendererGone(report: PageRendererGone): void {
        this.mainFrames.delete(report.pageId);
        this.pickers.get(report.pageId)?.end();
    }

    // #endregion

    // #region Actions - Messages

    /** Answers one message from the bridge in one of a shown page's documents. */
    public override contentMessagePosted(presentation: ContentMessagePosted): void {
        if (presentation.handler !== ContentBridge.cosmeticFilter.handlerName) return;
        if (!this.attached.has(presentation.pageId)) return;
        const page = this.session.core.state.pages.get(presentation.pageId);
        const site = page?.live.url;
        const message = this.read(presentation.body);
        if (!page || !site || !PageCosmetics.webAddress.test(site) || typeof message?.url !== "string") return;
        const first = message.first === true;
        const { frame } = presentation;
        if (frame.isMainFrame) {
            this.mainFrames.set(page.id, frame.id);
            const picker = this.pickerOf(page.id, frame.id);
            if (first) picker.end();
            if (message.picker) {
                picker.apply(message.picker, frame.id);
                if (picker.active && !this.shown.has(page.id)) picker.cancel();
                return;
            }
            if (typeof message.block === "string") {
                // Only what the running picker holds, as the bar shows it.
                if (picker.active && message.block === picker.selector)
                    void this.session.core.sendQuietly(BlockElement({ pageUrl: site, selector: message.block }));
                return;
            }
        }
        const question = DocumentCosmetics({
            spaceId: page.spaceId,
            siteUrl: site,
            documentUrl: message.url,
            first,
            classes: this.strings(message.classes),
            ids: this.strings(message.ids),
            resources: this.resources(message.resources),
        });
        void this.session.core.query(question).then(
            (answer) => this.answer(page.id, frame.id, answer, first),
            () => undefined,
        );
    }

    /** Sends a document its answer; a blocking document with nothing new to hide needs none. */
    private answer(pageId: string, frameId: string, answer: CosmeticFilters, first: boolean): void {
        if (!this.attached.has(pageId)) return;
        const empty = answer.style.length === 0 && answer.procedural.length === 0 && answer.collapse.length === 0;
        if (answer.blocks && empty && !first) return;
        const reply = {
            blocks: answer.blocks,
            style: answer.style,
            procedural: answer.procedural,
            collapse: answer.collapse,
        };
        void this.evaluate(pageId, frameId, `const answer = ${JSON.stringify(reply)};\n${PageCosmetics.applyScript}`);
    }

    private evaluate(pageId: string, frameId: string, source: string): Promise<boolean> {
        const evaluation = EvaluateContentScript({ pageId, evaluationId: crypto.randomUUID(), source, frameId });
        return this.session.core.request(evaluation).catch(() => false);
    }

    // #endregion

    // #region Actions - Reading

    /** The bridge's message in `body`, or null where it isn't one. */
    private read(body: string): CosmeticMessage | null {
        try {
            const parsed: unknown = JSON.parse(body);
            return parsed !== null && typeof parsed === "object" ? (parsed as CosmeticMessage) : null;
        } catch {
            return null;
        }
    }

    private strings(values: readonly unknown[] | undefined): string[] {
        return Array.isArray(values) ? values.filter((value): value is string => typeof value === "string") : [];
    }

    private resources(values: readonly ReportedResource[] | undefined): PageResource[] {
        if (!Array.isArray(values)) return [];
        return values.flatMap((resource) => {
            const kind = PageResourceKind.named(resource.kind ?? null);
            return kind && typeof resource.url === "string" ? [{ kind, url: resource.url }] : [];
        });
    }

    /** The picker of the page `pageId` names, made for its top document `frameId` when it has none yet. */
    private pickerOf(pageId: string, frameId: string): ElementPicker {
        const known = this.pickers.get(pageId);
        if (known) return known;
        const picker = new ElementPicker(this.session.core, pageId, frameId);
        this.pickers.set(pageId, picker);
        return picker;
    }

    // #endregion
}
