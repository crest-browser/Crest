import { type PopoverPlacement, type PopoverRoom, PopoverSide } from "./PopoverSide";

/** The preferred edge of an anchor for a popover, with or without a hanging arrow. */
export class PopoverEdge {
    // #region Static Variables

    /** A panel aligned by the center of its anchor on the trailing edge. */
    public static readonly trailing = new PopoverEdge("trailing", false);

    /** A panel that tries to hang below its anchor, with an arrow. */
    public static readonly bottom = new PopoverEdge("bottom", true);

    /** The edges supported by the popover component's prop. */
    public static readonly all = [PopoverEdge.trailing, PopoverEdge.bottom];

    // #endregion

    // #region Variables

    private readonly name: string;
    private readonly hangs: boolean;

    // #endregion

    // #region Constructors

    private constructor(name: string, hangs: boolean) {
        this.name = name;
        this.hangs = hangs;
    }

    // #endregion

    // #region Actions - Placement

    /** Reifies the edge a caller names, using the trailing edge when omitted. */
    public static named(name: string | undefined): PopoverEdge {
        return PopoverEdge.all.find((edge) => edge.name === name) ?? PopoverEdge.trailing;
    }

    /** Measures the panel against the window and finds its position. */
    public place(anchor: DOMRect, panel: HTMLElement): PopoverPlacement {
        const width = panel.offsetWidth;
        const height = panel.offsetHeight;
        const margin = PopoverSide.margin;
        const middleY = anchor.top + anchor.height / 2;
        const top = this.clamp(middleY - height / 2, margin, innerHeight - height - margin);
        if (!this.hangs) return { left: anchor.right + 10, top };
        const middleX = anchor.left + anchor.width / 2;
        const left = this.clamp(middleX - width / 2, margin, innerWidth - width - margin);
        const end = PopoverSide.arrowWidth / 2 + 16;
        const room: PopoverRoom = {
            anchor,
            width,
            height,
            left,
            top,
            arrowX: this.clamp(middleX - left, end, width - end),
            arrowY: this.clamp(middleY - top, end, height - end),
            windowWidth: innerWidth,
            windowHeight: innerHeight,
        };
        for (const side of PopoverSide.all) {
            const fit = side.fit(room);
            if (fit) return fit;
        }
        return {
            left,
            top: Math.min(anchor.bottom + PopoverSide.reach, innerHeight - height - margin),
            side: PopoverSide.below,
            along: room.arrowX,
        };
    }

    private clamp(value: number, low: number, high: number): number {
        return Math.max(low, Math.min(value, high));
    }

    // #endregion
}
