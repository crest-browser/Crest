import type { UtilityListRow, UtilityListSection } from "@crest/contracts";

// #region Types

export interface TimelineTrack {
    readonly offset: number;
    readonly width: number | null;
}

export interface TimelineTracks {
    readonly columns: readonly TimelineTrack[];
    readonly rowGap: number;
    readonly topPadding: number;
    readonly bottomPadding: number;
}

export interface TimelineSection {
    readonly section: UtilityListSection;
    readonly top: number;
}

export interface TimelineItem {
    readonly row: UtilityListRow;
    readonly index: number;
    readonly sectionIndex: number;
    readonly section: TimelineSection;
    readonly track: TimelineTrack;
    readonly line: TimelineLine;
}

interface TimelineLine {
    readonly top: number;
    readonly bottom: number;
    readonly first: number;
    readonly count: number;
}

// #endregion

/** Positions the core's sections and items without constructing their views. */
export class LibraryTimelineLayout {
    // #region Variables

    public readonly height: number;
    public readonly items: readonly TimelineItem[];
    private readonly lines: readonly TimelineLine[];
    private readonly byId: ReadonlyMap<string, TimelineItem>;

    // #endregion

    // #region Constructors

    public constructor(
        sections: readonly UtilityListSection[],
        tracks: TimelineTracks,
        headingHeight: (id: string) => number,
        itemHeight: (id: string) => number,
    ) {
        const items: TimelineItem[] = [];
        const lines: TimelineLine[] = [];
        const byId = new Map<string, TimelineItem>();
        const columns = tracks.columns.length;
        let top = 0;
        for (const section of sections) {
            const placed = { section, top };
            top += headingHeight(section.id) + tracks.topPadding;
            for (let start = 0; start < section.rows.length; start += columns) {
                const rows = section.rows.slice(start, start + columns);
                const height = Math.max(...rows.map((row) => itemHeight(row.id)));
                const line = { top, bottom: top + height, first: items.length, count: rows.length };
                lines.push(line);
                rows.forEach((row, column) => {
                    const item = {
                        row,
                        index: items.length,
                        sectionIndex: start + column,
                        section: placed,
                        track: tracks.columns[column],
                        line,
                    };
                    items.push(item);
                    byId.set(row.id, item);
                });
                top = line.bottom + tracks.rowGap;
            }
            if (section.rows.length > 0) top -= tracks.rowGap;
            top += tracks.bottomPadding;
        }
        this.height = top;
        this.items = items;
        this.lines = lines;
        this.byId = byId;
    }

    // #endregion

    // #region Actions - Lookup

    public item(id: string): TimelineItem | undefined {
        return this.byId.get(id);
    }

    public firstAt(offset: number): TimelineItem | undefined {
        const index = this.lineAt(offset);
        return this.items[this.lines[index]?.first ?? this.items.length - 1];
    }

    public visible(from: number, to: number): readonly TimelineItem[] {
        const first = this.lines[this.lineAt(from)]?.first;
        if (first === undefined) return [];
        const last = this.lines[this.lineAt(to)];
        return this.items.slice(first, last ? last.first + last.count : this.items.length);
    }

    public nextLine(item: TimelineItem, direction: number): TimelineItem | undefined {
        const line = this.lines[this.lineAt(item.line.top) + direction];
        return line && this.inColumn(line, item);
    }

    public page(item: TimelineItem, distance: number): TimelineItem {
        const index = Math.min(this.lines.length - 1, this.lineAt(item.line.top + distance));
        return this.inColumn(this.lines[index], item);
    }

    private inColumn(line: TimelineLine, item: TimelineItem): TimelineItem {
        return this.items[line.first + Math.min(item.index - item.line.first, line.count - 1)];
    }

    private lineAt(offset: number): number {
        let lower = 0;
        let upper = this.lines.length;
        while (lower < upper) {
            const middle = Math.floor((lower + upper) / 2);
            if (this.lines[middle].bottom > offset) upper = middle;
            else lower = middle + 1;
        }
        return lower;
    }

    // #endregion
}
