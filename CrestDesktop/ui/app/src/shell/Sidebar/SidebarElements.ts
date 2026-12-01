import type { Attachment } from "svelte/attachments";

/** The row elements through which a window applies keyboard focus and anchors popovers. */
export class SidebarElements {
    // #region Variables

    private readonly elements: Map<string, Set<HTMLElement>>;
    private readonly items: WeakMap<Element, string>;

    // #endregion

    // #region Constructors

    /** Starts before any rows are mounted. */
    public constructor() {
        this.elements = new Map();
        this.items = new WeakMap();
    }

    // #endregion

    // #region Actions - Reading

    /** Whether a page is a neighbour retained by the Space pager. */
    public static inOtherSpace(element: Element): boolean {
        return element.closest(".space-page[aria-hidden]") !== null;
    }

    /** The shown row registered for this key, when it is drawn. */
    public row(item: string): HTMLElement | undefined {
        const elements = this.elements.get(item);
        if (!elements) return undefined;
        for (const element of elements) if (!SidebarElements.inOtherSpace(element)) return element;
        return undefined;
    }

    /** The selection item represented by a focused row. */
    public itemAt(row: Element | null): string | undefined {
        return row ? this.items.get(row) : undefined;
    }

    /** Whether an element is inside a selectable row of this sidebar. */
    public contains(target: Element): boolean {
        return !!target.closest(".sidebar-row.tab-row, .sidebar-row.folder-row, .pinned-tile");
    }

    /** Puts browser focus on the row in the unit and scrolls it into view. */
    public focus(unit: readonly string[]): void {
        for (const item of unit) {
            const row = this.row(item);
            if (!row) continue;
            row.focus({ preventScroll: true });
            row.scrollIntoView({ block: "nearest" });
            return;
        }
    }

    // #endregion

    // #region Actions - Mounting

    /**
     * Registers an element for this item while Svelte mounts it. A row that
     * stands for other rows, as a split group's header stands for its
     * members, gives the selection item it speaks for as `selects`.
     */
    public mount(item: string, selects: string = item): Attachment<HTMLElement> {
        return (element) => {
            const rows = this.elements.get(item) ?? new Set();
            rows.add(element);
            this.elements.set(item, rows);
            this.items.set(element, selects);
            return () => {
                this.items.delete(element);
                rows.delete(element);
                if (!rows.size) this.elements.delete(item);
            };
        };
    }

    // #endregion
}
