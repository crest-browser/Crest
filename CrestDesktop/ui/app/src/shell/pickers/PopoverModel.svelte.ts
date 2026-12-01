import { type Snippet, untrack } from "svelte";

import { SpecialKey } from "../../core/SpecialKey";
import { Portal } from "../../Portal";
import { SurfaceFocus } from "../SurfaceFocus";
import { PopoverEdge } from "./PopoverEdge";
import type { PopoverArrow, PopoverPlacement } from "./PopoverSide";

// #region Types

/** The anchor, contents and dismissal action furnished by the presenting surface. */
export interface PopoverProps {
    readonly anchor: DOMRect;
    readonly label: string;
    readonly children?: Snippet;
    readonly edge?: string;
    readonly ignore?: Element | null;
    readonly className?: string;
    onClose(): void;
}

// #endregion

/** Measures and dismisses a floating panel in the window, as the Mac's crestPopover does. */
export class PopoverModel {
    // #region Variables

    private readonly presentation: PopoverProps;
    private readonly edge: PopoverEdge;

    /** The popover's current DOM element. */
    public panel: HTMLDivElement | undefined;

    /** The measured panel position in the window. */
    public place: PopoverPlacement;

    /** The arrow, where the popover hangs from its anchor. */
    public readonly arrow: PopoverArrow | null;

    /** Mounts the popover above window chrome and clipping. */
    public readonly mount: ReturnType<typeof Portal.to>;

    // #endregion

    // #region Constructors

    /** Arranges the panel around the presentation's anchor and listens while it is open. */
    public constructor(presentation: PopoverProps) {
        this.presentation = presentation;
        this.panel = $state<HTMLDivElement>();
        const anchor = untrack(() => presentation.anchor);
        this.place = $state.raw<PopoverPlacement>({ left: anchor.right + 10, top: anchor.top });
        this.edge = $derived(PopoverEdge.named(this.presentation.edge));
        this.arrow = $derived.by(() => {
            const { side, along } = this.place;
            return side && along !== undefined ? side.arrow(along, this.panel?.offsetWidth ?? 0) : null;
        });
        this.mount = Portal.to(() => document.querySelector(".browser-window") ?? document.body);
        $effect(() => {
            const anchor = this.presentation.anchor;
            const edge = this.edge;
            untrack(() => {
                if (this.panel) this.place = edge.place(anchor, this.panel);
            });
        });
        $effect(() => this.listen());
    }

    // #endregion

    // #region Actions - Dismissing

    private listen(): () => void {
        const close = this.presentation.onClose;
        const ignore = this.presentation.ignore;
        const away = (event: PointerEvent): void => {
            if (event.target instanceof Node && (this.panel?.contains(event.target) || ignore?.contains(event.target)))
                return;
            close();
        };
        const escape = (event: KeyboardEvent): void => {
            if (
                event.defaultPrevented ||
                !SpecialKey.escape.matches(event) ||
                !this.panel ||
                !SurfaceFocus.isFront(this.panel)
            )
                return;
            event.preventDefault();
            event.stopPropagation();
            close();
        };
        window.addEventListener("pointerdown", away, true);
        window.addEventListener("keydown", escape);
        return () => {
            window.removeEventListener("pointerdown", away, true);
            window.removeEventListener("keydown", escape);
        };
    }

    // #endregion
}
