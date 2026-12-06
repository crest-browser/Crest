import { flushSync, untrack } from "svelte";

import type { UtilityListSections } from "@crest/contracts";

import { SpecialKey } from "../../core/SpecialKey";
import type { DownloadHand } from "./DownloadPickUp.svelte";
import {
    LibraryTimelineLayout,
    type TimelineItem,
    type TimelineSection,
    type TimelineTracks,
} from "./LibraryTimelineLayout";

// #region Types

interface TimelineSource {
    readonly answer: UtilityListSections;
    readonly search: string;
    readonly grid: boolean;
}

interface TimelineMeasurement {
    readonly id: string;
    readonly heading: boolean;
}

// #endregion

/** Keeps the Library's viewport, keyboard focus and a picked-up file in the rendered timeline. */
export class LibraryTimelineModel {
    // #region Static Variables

    private static readonly overscan = 180;
    private static readonly rowEstimate = 52;
    private static readonly tileEstimate = 126;
    private static readonly headingEstimate = 42;
    private static readonly rowTracks: TimelineTracks = {
        columns: [{ offset: 0, width: null }],
        rowGap: 0,
        topPadding: 0,
        bottomPadding: 0,
    };
    private static readonly itemSelector = "[data-timeline-index]";
    private static readonly actionSelector = "button:not(:disabled), a[href], [tabindex]";

    // #endregion

    // #region Variables

    private readonly source: TimelineSource;
    private readonly observed = new Map<Element, TimelineMeasurement>();
    private observer: ResizeObserver | null = null;
    private viewport: HTMLElement | null = null;
    private probe: HTMLElement | null = null;
    private trackStyle = "";
    private tracks = $state.raw(LibraryTimelineModel.rowTracks);
    private headingSizes = $state.raw<ReadonlyMap<string, number>>(new Map());
    private itemSizes = $state.raw<ReadonlyMap<string, number>>(new Map());
    private offset = $state(0);
    private viewportHeight = $state(480);
    private focusedId = $state<string | null>(null);
    private heldId = $state<string | null>(null);

    private readonly layout = $derived.by(() => {
        const headings = this.headingSizes;
        const items = this.itemSizes;
        const estimate = this.source.grid ? LibraryTimelineModel.tileEstimate : LibraryTimelineModel.rowEstimate;
        return new LibraryTimelineLayout(
            this.source.answer.sections,
            this.source.grid ? this.tracks : LibraryTimelineModel.rowTracks,
            (id) => headings.get(id) ?? LibraryTimelineModel.headingEstimate,
            (id) => items.get(id) ?? estimate,
        );
    });

    public get height(): number {
        return this.layout.height;
    }

    public get visibleSections(): readonly { readonly section: TimelineSection; readonly items: TimelineItem[] }[] {
        const from = Math.min(this.offset, Math.max(0, this.height - this.viewportHeight));
        const items = new Map(
            this.layout
                .visible(
                    from - LibraryTimelineModel.overscan,
                    from + this.viewportHeight + LibraryTimelineModel.overscan,
                )
                .map((item) => [item.index, item] as const),
        );
        for (const id of [this.focusedId, this.heldId]) {
            const item = id && this.layout.item(id);
            if (item) items.set(item.index, item);
        }
        const bySection = new Map<TimelineSection, TimelineItem[]>();
        for (const item of [...items.values()].sort((left, right) => left.index - right.index)) {
            const sectionItems = bySection.get(item.section) ?? [];
            sectionItems.push(item);
            bySection.set(item.section, sectionItems);
        }
        return [...bySection].map(([section, items]) => ({ section, items }));
    }

    // #endregion

    // #region Constructors

    public constructor(source: TimelineSource) {
        this.source = source;
        const search = $derived(source.search);
        const filter = $derived(source.answer.filter);
        const grid = $derived(source.grid);
        $effect.pre(() => {
            void search;
            void filter;
            untrack(() => this.scrollToStart());
        });
        $effect.pre(() => {
            void grid;
            untrack(() => {
                this.headingSizes = new Map();
                this.itemSizes = new Map();
                this.heldId = null;
                this.scrollToStart();
            });
        });
    }

    // #endregion

    // #region Actions - Measuring

    public observeViewport(viewport: HTMLElement): () => void {
        this.viewport = viewport;
        const events = new AbortController();
        viewport.addEventListener("focusin", (event) => this.focused(event), { signal: events.signal });
        viewport.addEventListener("focusout", (event) => this.blurred(event), { signal: events.signal });
        viewport.addEventListener("keydown", (event) => this.keydown(event), { signal: events.signal });
        const resize = new ResizeObserver(() => this.resized());
        resize.observe(viewport);
        return () => {
            events.abort();
            resize.disconnect();
            this.viewport = null;
        };
    }

    public observeTracks(probe: HTMLElement): () => void {
        this.probe = probe;
        const resize = new ResizeObserver(() => this.resized());
        resize.observe(probe);
        return () => {
            resize.disconnect();
            this.probe = null;
            this.trackStyle = "";
        };
    }

    public observeHeading(element: HTMLElement, id: string): () => void {
        return this.observe(element, { id, heading: true });
    }

    public observeItem(element: HTMLElement, id: string): () => void {
        return this.observe(element, { id, heading: false });
    }

    private observe(element: HTMLElement, sample: TimelineMeasurement): () => void {
        const observer = (this.observer ??= new ResizeObserver((entries) => this.measured(entries)));
        this.observed.set(element, sample);
        observer.observe(element, { box: "border-box" });
        return () => {
            this.observed.delete(element);
            observer.unobserve(element);
        };
    }

    private measured(entries: readonly ResizeObserverEntry[]): void {
        const headings = new Map(this.headingSizes);
        const items = new Map(this.itemSizes);
        let changed = false;
        for (const entry of entries) {
            const sample = this.observed.get(entry.target);
            const size = entry.borderBoxSize[0].blockSize;
            if (!sample || size <= 0) continue;
            const sizes = sample.heading ? headings : items;
            if (sizes.get(sample.id) === size) continue;
            sizes.set(sample.id, size);
            changed = true;
        }
        if (!changed) return;
        this.keepViewport(() => {
            this.headingSizes = headings;
            this.itemSizes = items;
        });
    }

    private resized(): void {
        const viewport = this.viewport;
        if (!viewport || viewport.clientHeight === 0) return;
        this.viewportHeight = viewport.clientHeight;
        const probe = this.probe;
        if (!probe) return;
        const style = getComputedStyle(probe);
        const key = [
            style.gridTemplateColumns,
            style.columnGap,
            style.rowGap,
            style.paddingBlockStart,
            style.paddingBlockEnd,
        ].join(";");
        if (key === this.trackStyle) return;
        const widths = style.gridTemplateColumns.split(" ").map((value) => Number.parseFloat(value));
        if (!widths.every((width) => width > 0)) return;
        this.trackStyle = key;
        let offset = 0;
        const gap = Number.parseFloat(style.columnGap);
        const columns = widths.map((width) => {
            const track = { offset, width };
            offset += width + gap;
            return track;
        });
        this.keepViewport(() => {
            this.tracks = {
                columns,
                rowGap: Number.parseFloat(style.rowGap),
                topPadding: Number.parseFloat(style.paddingBlockStart),
                bottomPadding: Number.parseFloat(style.paddingBlockEnd),
            };
        });
    }

    // #endregion

    // #region Actions - Scrolling

    public scrolled(viewport: HTMLElement): void {
        this.offset = viewport.scrollTop;
    }

    private scrollToStart(): void {
        if (this.viewport) this.viewport.scrollTop = 0;
        this.offset = 0;
    }

    /** Keeps the first visible item in place when the grid reflows or a measured height changes. */
    private keepViewport(update: () => void): void {
        const viewport = this.viewport;
        const top = viewport?.scrollTop ?? 0;
        const anchor = top > 0 ? this.layout.firstAt(top) : undefined;
        flushSync(update);
        if (!viewport || !anchor) return;
        const placed = this.layout.item(anchor.row.id);
        if (!placed) return;
        viewport.scrollTop = placed.line.top + top - anchor.line.top;
        this.scrolled(viewport);
    }

    // #endregion

    // #region Actions - Input

    /** The existing pickup keeps its origin mounted until the file has been put down. */
    public hand(id: string): DownloadHand {
        return {
            press: (down) => this.hold(id, down),
            lift: () => this.hold(id, true),
            put: () => this.hold(id, false),
        };
    }

    private hold(id: string, held: boolean): void {
        if (held) this.heldId = id;
        if (!held && this.heldId === id) this.heldId = null;
    }

    private elementOf(target: EventTarget | null): HTMLElement | null {
        return target instanceof Element ? target.closest<HTMLElement>(LibraryTimelineModel.itemSelector) : null;
    }

    private focused(event: FocusEvent): void {
        const element = this.elementOf(event.target);
        const item = element && this.layout.items[Number(element.dataset.timelineIndex)];
        this.focusedId = item ? item.row.id : null;
    }

    private blurred(event: FocusEvent): void {
        if (this.viewport?.contains(this.elementOf(event.relatedTarget))) return;
        // Chromium can blur a control while Svelte is removing the outgoing view.
        queueMicrotask(() => {
            const viewport = this.viewport;
            if (viewport && !viewport.contains(this.elementOf(viewport.ownerDocument.activeElement)))
                this.focusedId = null;
        });
    }

    private keydown(event: KeyboardEvent): void {
        if (event.defaultPrevented || event.altKey || event.ctrlKey || event.metaKey) return;
        const key = SpecialKey.pressedBy(event);
        if (event.shiftKey && key !== SpecialKey.tab) return;
        const element = this.elementOf(event.target);
        const item = element && this.layout.items[Number(element.dataset.timelineIndex)];
        const viewport = this.viewport;
        if (!viewport || !element || !item) return;

        const next = this.destination(key, item, event, element, viewport.matches(":dir(rtl)"));
        if (!next) return;
        event.preventDefault();
        flushSync(() => {
            viewport.scrollTop = Math.min(
                next.line.top,
                Math.max(viewport.scrollTop, next.line.bottom - viewport.clientHeight),
            );
            this.scrolled(viewport);
        });
        const destination = viewport.querySelector<HTMLElement>(`[data-timeline-index="${next.index}"]`);
        if (!destination) return;
        const actions = this.actions(destination);
        const control = event.shiftKey ? actions.at(-1) : actions[0];
        (control ?? destination).focus({ preventScroll: true });
    }

    private destination(
        key: SpecialKey | undefined,
        item: TimelineItem,
        event: KeyboardEvent,
        element: HTMLElement,
        rtl: boolean,
    ): TimelineItem | undefined {
        const { items } = this.layout;
        if (key === SpecialKey.home) return items[0];
        if (key === SpecialKey.end) return items.at(-1);
        if (key === SpecialKey.upArrow) return this.layout.nextLine(item, -1);
        if (key === SpecialKey.downArrow) return this.layout.nextLine(item, 1);
        if (key === SpecialKey.pageUp) return this.layout.page(item, -this.viewportHeight);
        if (key === SpecialKey.pageDown) return this.layout.page(item, this.viewportHeight);
        if (this.source.grid && key === SpecialKey.leftArrow) return items[item.index + (rtl ? 1 : -1)];
        if (this.source.grid && key === SpecialKey.rightArrow) return items[item.index + (rtl ? -1 : 1)];
        if (key !== SpecialKey.tab) return undefined;
        const actions = this.actions(element);
        const edge = event.shiftKey ? actions[0] : actions.at(-1);
        if (edge && edge !== event.target) return undefined;
        return items[item.index + (event.shiftKey ? -1 : 1)];
    }

    private actions(item: HTMLElement): HTMLElement[] {
        return [...item.querySelectorAll<HTMLElement>(LibraryTimelineModel.actionSelector)].filter(
            (element) => element.tabIndex >= 0 && element.getClientRects().length > 0 && !element.closest("[inert]"),
        );
    }

    // #endregion
}
