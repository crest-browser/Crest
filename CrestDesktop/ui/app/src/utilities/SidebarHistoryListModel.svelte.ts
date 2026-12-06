import { flushSync, untrack } from "svelte";

import type { UtilityListRow, UtilityListSection, UtilityListSections } from "@crest/contracts";

import { SpecialKey } from "../core/SpecialKey";

// #region Types

type HistorySection = {
    readonly section: UtilityListSection;
    readonly top: number;
    readonly start: number;
    readonly headingSize: number;
};

type HistoryLayout = {
    readonly sections: readonly HistorySection[];
    readonly indices: ReadonlyMap<string, number>;
    readonly height: number;
};

type VisibleHistorySection = {
    readonly section: UtilityListSection;
    readonly top: string;
    readonly rows: readonly {
        readonly row: UtilityListRow;
        readonly sectionIndex: number;
        readonly index: number;
        readonly top: string;
    }[];
};

// #endregion

/** Positions all of the core's History sections and mounts only the viewport, a margin and any focused row. */
export class SidebarHistoryListModel {
    // #region Static Variables

    private static readonly rowSize = 46;
    private static readonly estimatedHeadingSize = 24;
    private static readonly overscan = 4 * SidebarHistoryListModel.rowSize;
    private static readonly rowSlot = "[data-history-index]";

    // #endregion

    // #region Variables

    public readonly rowHeight = `${SidebarHistoryListModel.rowSize}px`;
    private readonly layout: HistoryLayout;
    private headingSizes = $state.raw<ReadonlyMap<string, number>>(new Map());
    private viewport: HTMLElement | null = null;
    private viewportHeight = $state(480);
    private offset = $state(0);
    private focusedId = $state<string | null>(null);
    private readonly tabStop = $derived.by(() => this.focusedIndex ?? this.firstVisibleIndex);

    public get height(): string {
        return `${this.layout.height}px`;
    }

    private get scrollOffset(): number {
        return Math.min(this.offset, Math.max(0, this.layout.height - this.viewportHeight));
    }

    private get focusedIndex(): number | undefined {
        return this.focusedId === null ? undefined : this.layout.indices.get(this.focusedId);
    }

    private get firstVisibleIndex(): number {
        const section = this.layout.sections.findLast(({ top }) => top <= this.scrollOffset);
        if (!section) return 0;
        const relative = Math.floor(
            (this.scrollOffset - section.top - section.headingSize) / SidebarHistoryListModel.rowSize,
        );
        return section.start + Math.max(0, relative);
    }

    public get visibleSections(): readonly VisibleHistorySection[] {
        const start = this.scrollOffset - SidebarHistoryListModel.overscan;
        const end = this.scrollOffset + this.viewportHeight + SidebarHistoryListModel.overscan;
        return this.layout.sections.flatMap((section) => this.visibleRows(section, start, end));
    }

    // #endregion

    // #region Constructors

    public constructor(answer: () => UtilityListSections, search: () => string) {
        this.layout = $derived.by(() => this.arrange(answer().sections));
        const answeredSearch = $derived(search());
        const filter = $derived(answer().filter);
        $effect.pre(() => {
            void answeredSearch;
            void filter;
            untrack(() => this.resetScroll());
        });
    }

    // #endregion

    // #region Actions - Layout

    private arrange(sections: readonly UtilityListSection[]): HistoryLayout {
        let top = 0;
        let start = 0;
        const indices = new Map<string, number>();
        const sizes = this.headingSizes;
        const positions = sections.map((section) => {
            const headingSize = sizes.get(section.id) ?? SidebarHistoryListModel.estimatedHeadingSize;
            const position = { section, top, start, headingSize };
            section.rows.forEach((row, index) => indices.set(row.id, start + index));
            start += section.rows.length;
            top += headingSize + section.rows.length * SidebarHistoryListModel.rowSize;
            return position;
        });
        return { sections: positions, indices, height: top };
    }

    private visibleRows(
        { section, top, start, headingSize }: HistorySection,
        from: number,
        to: number,
    ): VisibleHistorySection[] {
        const { rowSize } = SidebarHistoryListModel;
        const count = section.rows.length;
        const rowsTop = top + headingSize;
        const first = Math.max(0, Math.floor((from - rowsTop) / rowSize));
        const end = Math.min(count, Math.ceil((to - rowsTop) / rowSize));
        const focused = (this.focusedIndex ?? -1) - start;
        const containsFocus = focused >= 0 && focused < count;
        if (!containsFocus && (to <= top || from >= rowsTop + count * rowSize)) return [];

        const indices = Array.from({ length: Math.max(0, end - first) }, (_, index) => first + index);
        if (containsFocus && (focused < first || focused >= end)) {
            indices.push(focused);
            indices.sort((left, right) => left - right);
        }
        return [
            {
                section,
                top: `${top}px`,
                rows: indices.map((sectionIndex) => ({
                    row: section.rows[sectionIndex],
                    sectionIndex,
                    index: start + sectionIndex,
                    top: `${headingSize + sectionIndex * rowSize}px`,
                })),
            },
        ];
    }

    /** Keeps virtual row offsets in step with the shared heading's natural height, including wrapped captions. */
    public observeHeading(heading: HTMLHeadingElement, sectionId: string): () => void {
        const observer = new ResizeObserver(([entry]) => {
            const size = entry.borderBoxSize[0].blockSize;
            const previous = this.headingSizes.get(sectionId) ?? SidebarHistoryListModel.estimatedHeadingSize;
            if (size <= 0 || size === previous) return;
            const updated = new Map(this.headingSizes);
            updated.set(sectionId, size);
            this.headingSizes = updated;
        });
        observer.observe(heading, { box: "border-box" });
        return () => observer.disconnect();
    }

    // #endregion

    // #region Actions - Scrolling

    public observeViewport(viewport: HTMLElement): () => void {
        this.viewport = viewport;
        const resize = (): void => {
            if (viewport.clientHeight > 0) this.viewportHeight = viewport.clientHeight;
            this.scrolled(viewport);
        };
        const focus = (event: FocusEvent): void => this.focused(event);
        const blur = (event: FocusEvent): void => this.blurred(event);
        const keydown = (event: KeyboardEvent): void => this.keydown(event);
        const observer = new ResizeObserver(resize);
        observer.observe(viewport);
        resize();
        viewport.addEventListener("focusin", focus);
        viewport.addEventListener("focusout", blur);
        viewport.addEventListener("keydown", keydown);
        return () => {
            observer.disconnect();
            viewport.removeEventListener("focusin", focus);
            viewport.removeEventListener("focusout", blur);
            viewport.removeEventListener("keydown", keydown);
            this.viewport = null;
        };
    }

    public scrolled(viewport: HTMLElement): void {
        this.offset = viewport.scrollTop;
    }

    private resetScroll(): void {
        if (this.viewport) this.viewport.scrollTop = 0;
        this.offset = 0;
    }

    // #endregion

    // #region Actions - Focus

    /** One Tab entry point at the focused row or the first visible row. */
    public tabIndex(index: number): number {
        return index === this.tabStop ? 0 : -1;
    }

    private rowIndex(target: EventTarget | null): number | undefined {
        if (!(target instanceof HTMLButtonElement)) return undefined;
        const index = target.closest<HTMLElement>(SidebarHistoryListModel.rowSlot)?.dataset.historyIndex;
        return index === undefined ? undefined : Number(index);
    }

    private focused(event: FocusEvent): void {
        const index = this.rowIndex(event.target);
        if (index === undefined) return;
        const section = this.layout.sections.findLast(({ start }) => start <= index);
        this.focusedId = section?.section.rows[index - section.start]?.id ?? null;
    }

    private blurred(event: FocusEvent): void {
        if (this.rowIndex(event.relatedTarget) === undefined) this.focusedId = null;
    }

    private keydown(event: KeyboardEvent): void {
        if (event.defaultPrevented || event.altKey || event.ctrlKey || event.metaKey) return;
        const viewport = this.viewport;
        const index = this.rowIndex(event.target);
        if (!viewport || index === undefined) return;
        const key = SpecialKey.pressedBy(event);
        if (event.shiftKey && key !== SpecialKey.tab) return;

        const last = this.layout.indices.size - 1;
        const next = this.destination(key, index, last, event.shiftKey);
        if (next === undefined) return;
        const section = this.layout.sections.findLast(({ start }) => start <= next);
        if (!section) return;
        event.preventDefault();

        const { rowSize } = SidebarHistoryListModel;
        const top = section.top + section.headingSize + (next - section.start) * rowSize;
        const bottom = top + rowSize;
        flushSync(() => {
            viewport.scrollTop = Math.min(top, Math.max(viewport.scrollTop, bottom - viewport.clientHeight));
            this.scrolled(viewport);
        });
        viewport
            .querySelector<HTMLButtonElement>(`[data-history-index="${next}"] button`)
            ?.focus({ preventScroll: true });
    }

    private destination(
        key: SpecialKey | undefined,
        current: number,
        last: number,
        backwards: boolean,
    ): number | undefined {
        if (key === SpecialKey.home) return 0;
        if (key === SpecialKey.end) return last;
        if (key === SpecialKey.upArrow) return Math.max(0, current - 1);
        if (key === SpecialKey.downArrow) return Math.min(last, current + 1);
        const page = Math.max(1, Math.floor(this.viewportHeight / SidebarHistoryListModel.rowSize));
        if (key === SpecialKey.pageUp) return Math.max(0, current - page);
        if (key === SpecialKey.pageDown) return Math.min(last, current + page);
        if (key !== SpecialKey.tab) return undefined;
        const next = current + (backwards ? -1 : 1);
        return next >= 0 && next <= last ? next : undefined;
    }

    // #endregion
}
