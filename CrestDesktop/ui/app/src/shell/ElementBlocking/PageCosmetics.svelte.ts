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
    type PageResource,
    PageResourceKind,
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
 * own filters (`BlockElement`). A page's documents run the bridge from the
 * first that starts once the window shows it.
 */
export class PageCosmetics extends EnginePresentationResponder {
    // #region Static Variables

    /** Each window's bridge, by the session it is open over. */
    private static readonly windows = new WeakMap<Session, PageCosmetics>();

    /** Gives a failed source request one retry after the current page turn. */
    private static readonly sourceRetryDelay = 250;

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
    /** The pages whose documents run the bridge. */
    private readonly attached = new Map<string, symbol>();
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
            const pageIds = pages.livePageIds;
            untrack(() => this.follow(pageIds));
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

    /** Runs the bridge in each page the window shows, and forgets the pages it no longer shows. */
    private follow(pageIds: ReadonlySet<string>): void {
        if (!this.session.shell) return;
        for (const pageId of this.attached.keys()) {
            if (pageIds.has(pageId)) continue;
            this.attached.delete(pageId);
            this.mainFrames.delete(pageId);
            this.pickers.delete(pageId);
        }
        for (const pageId of pageIds) {
            if (this.attached.has(pageId)) continue;
            const attachment = Symbol();
            this.attached.set(pageId, attachment);
            void this.attach(pageId, attachment);
        }
    }

    private async attach(pageId: string, attachment: symbol): Promise<void> {
        const { core } = this.session;
        const source = await this.source();
        if (this.attached.get(pageId) !== attachment) return;
        const added = source
            ? await core.request(AddContentScript({ pageId, source, mainFrameOnly: false })).catch(() => false)
            : false;
        if (!added && this.attached.get(pageId) === attachment) this.attached.delete(pageId);
    }

    private source(): Promise<string | null> {
        return (this.script ??= this.loadSource());
    }

    private async loadSource(): Promise<string | null> {
        let source = await this.requestSource();
        if (!source) {
            await new Promise<void>((resolve) => setTimeout(resolve, PageCosmetics.sourceRetryDelay));
            if (this.attached.size > 0) source = await this.requestSource();
        }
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
     * that document's bridge first reported.
     */
    public pick(pageId: string, fromContextMenu: boolean): void {
        const frameId = this.mainFrames.get(pageId);
        if (!frameId) return;
        const [red, green, blue] = brandTheme.accent.light;
        const options = { accent: `rgb(${red} ${green} ${blue})`, fromContextMenu };
        void this.evaluate(pageId, frameId, `const options = ${JSON.stringify(options)};\n${PageCosmetics.pickScript}`);
    }

    /** A new top document has no picker running. */
    public override pageNavigationCommitted(presentation: PageNavigationCommitted): void {
        this.pickers.get(presentation.pageId)?.end();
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
