import { tick } from "svelte";

import type { ShellTransport } from "@crest/core-client";
import { motion as tokens } from "@crest/design";

import { Timed } from "../animation/Timed";
import type { WindowAppearance } from "../appearance/WindowAppearance.svelte";
import { ShownPage } from "./ShownPage";
import { SidebarFlight } from "./SidebarFlight";
import { SidebarSlotModel } from "./SidebarSlotModel.svelte";
import { SurfaceFocus } from "./SurfaceFocus";
import { WindowFrameState } from "./WindowFrameState";

// #region Types

export interface TitleBarVisibilityInput {
    readonly shell: ShellTransport;
    readonly appearance: WindowAppearance | undefined;
    readonly floating: boolean;
    readonly menuOpen: boolean;
}

// #endregion

/** The title bar follows the sidebar's edge delay, retreat margin and spring motion. */
export class TitleBarVisibility {
    // #region Variables

    public element = $state.raw<HTMLElement | null>(null);
    public hidden = $state(true);
    public animating = $state(false);
    public heldOpen = $state(false);
    private focusInside = $state(false);
    private flight: SidebarFlight | null = null;
    private reveal: ReturnType<typeof setTimeout> | undefined;
    private retreatFrame: number | null = null;
    private outside = false;
    private pointer: { x: number; y: number } | null = null;
    private readonly input: TitleBarVisibilityInput;

    /** The embedded page needs the same temporary mouse surface as the floating sidebar. */
    public get tracksRetreat(): boolean {
        return (
            this.input.floating &&
            !this.hidden &&
            !this.animating &&
            (this.heldOpen || !this.focusInside) &&
            !this.input.menuOpen &&
            !WindowFrameState.frameOf(this.input.shell).inMoveSizeLoop
        );
    }

    // #endregion

    // #region Constructors

    public constructor(input: TitleBarVisibilityInput) {
        this.input = input;
        $effect(() => {
            const shell = this.input.shell;
            void shell.trackCaptionPointer(this.input.floating).catch(() => undefined);
            return () => {
                void shell.trackCaptionPointer(false).catch(() => undefined);
            };
        });
        $effect(() => this.listen());
        $effect(() => {
            const frame = WindowFrameState.frameOf(this.input.shell);
            if (!frame.active) {
                clearTimeout(this.reveal);
                this.reveal = undefined;
                this.heldOpen = false;
                this.outside = false;
                this.pointer = null;
            }
            // Windows owns the pointer while it crosses a native caption region.
            if (frame.captionHovered) {
                this.pointer = null;
                if ((frame.captionPointerFractionY ?? -1) >= 0) this.outside = false;
            }
            if (!this.input.menuOpen) this.retreat();
        });
        $effect(() => {
            if (!this.input.floating) {
                this.heldOpen = false;
                this.flight?.cancel();
                this.flight = null;
                this.animating = false;
                this.element?.style.removeProperty("top");
                this.hidden = true;
            }
        });
    }

    // #endregion

    // #region Actions - Reveal

    /** Starts the shared edge-hover delay before revealing the title bar. */
    public reach(): void {
        if (!this.input.floating || this.reveal !== undefined || !WindowFrameState.frameOf(this.input.shell).active)
            return;
        const delay = this.input.appearance?.current.sidebarRevealDelay ?? 0;
        this.reveal = setTimeout(() => {
            this.reveal = undefined;
            this.show();
        }, delay);
    }

    /** Reveals the title bar immediately when its edge is clicked or tapped. */
    public revealNow(): void {
        if (!this.input.floating) return;
        this.heldOpen = true;
        this.show();
    }

    /** Reveals the window buttons before moving keyboard focus into them. */
    public async revealFromKeyboard(): Promise<void> {
        if (SurfaceFocus.hasModal) return;
        this.revealNow();
        await tick();
        const flight = this.flight;
        if (flight) await flight.finished.catch(() => undefined);
        if (!this.heldOpen || this.hidden || SurfaceFocus.hasModal) return;
        this.element?.querySelector<HTMLButtonElement>(".window-control")?.focus({ preventScroll: true });
    }

    /** Ends an explicit reveal; Escape returns the keyboard to the page. */
    public dismiss(restoreFocus = false): void {
        this.heldOpen = false;
        this.outside = false;
        this.focusInside = false;
        clearTimeout(this.reveal);
        this.reveal = undefined;
        if (this.input.floating && !this.hidden) this.move(true);
        if (restoreFocus) ShownPage.focus();
    }

    /** Keeps controls available while keyboard focus is inside the title bar. */
    public focus(): void {
        queueMicrotask(() => {
            const active = document.activeElement;
            this.focusInside =
                active instanceof HTMLElement && !!this.element?.contains(active) && active.matches(":focus-visible");
            this.retreat();
        });
    }

    // #endregion

    // #region Actions - Visibility

    private show(): void {
        clearTimeout(this.reveal);
        this.reveal = undefined;
        if (this.input.menuOpen && this.hidden) return;
        if (this.input.floating && this.hidden) this.move(false);
    }

    private retreat(): void {
        if (this.retreatFrame !== null) return;
        // Client leave and native caption hover arrive through separate channels.
        // Let both finish before deciding whether the pointer left the bar.
        this.retreatFrame = requestAnimationFrame(() => {
            this.retreatFrame = null;
            this.retreatIfOutside();
        });
    }

    private retreatIfOutside(): void {
        if (!this.input.floating || this.hidden || !this.element) return;
        const frame = WindowFrameState.frameOf(this.input.shell);
        const bounds = this.element.getBoundingClientRect();
        // A client move is newer than the last native caption message.
        const pointerY =
            this.pointer?.y ?? (frame.captionHovered ? (frame.captionPointerFractionY ?? -1) * innerHeight : -1);
        const inside =
            pointerY !== undefined && pointerY >= 0 && pointerY <= bounds.bottom + SidebarSlotModel.retreatMargin;
        const panel = this.pointer
            ? (document.elementFromPoint(this.pointer.x, this.pointer.y)?.closest(".site-control-panel:not([inert])") ??
              null)
            : null;
        if (
            frame.active &&
            (this.heldOpen ||
                this.outside ||
                inside ||
                this.element.contains(panel) ||
                this.focusInside ||
                this.input.menuOpen ||
                frame.maximizeHovered ||
                frame.inMoveSizeLoop)
        )
            return;
        this.move(true);
    }

    private move(hidden: boolean): void {
        const element = this.element;
        if (!element) return;
        const previous = this.flight;
        const from = element.getBoundingClientRect().top;
        const velocity = previous?.velocity.y ?? 0;
        previous?.cancel();
        this.hidden = hidden;
        const destination = hidden ? -element.offsetHeight : 0;
        // SidebarFlight animates an offset from the committed layout position.
        element.style.top = hidden ? "calc(-1 * var(--title-bar-height))" : "0px";
        const factor = this.input.appearance?.sidebarMotionFactor ?? 1;
        if (!factor || Timed.reducesMotion()) {
            this.flight = null;
            this.animating = false;
            return;
        }
        const spring = hidden ? tokens.sidebarRetreat : tokens.sidebarReveal;
        const flight = new SidebarFlight(
            element,
            null,
            [],
            { ...spring, visualDuration: spring.visualDuration * factor },
            { x: 0, y: from - destination, dressing: 0, shadow: 0 },
            { x: 0, y: 0, dressing: 0, shadow: 0 },
            { x: 0, y: velocity, dressing: 0, shadow: 0 },
            null,
        );
        this.flight = flight;
        this.animating = true;
        void flight.finished.then(
            () => {
                if (this.flight !== flight) return;
                flight.cancel();
                this.flight = null;
                this.animating = false;
                this.retreat();
            },
            () => undefined,
        );
    }

    private listen(): () => void {
        const abort = new AbortController();
        const options = { signal: abort.signal, capture: true };
        window.addEventListener(
            "click",
            (event) => {
                if (!this.heldOpen || !(event.target instanceof Node) || this.element?.contains(event.target)) return;
                // Only the temporary ::after cover intercepts clicks that need
                // forwarding focus to the embedded page. Other controls keep focus.
                const onCover =
                    this.tracksRetreat &&
                    event.target instanceof Element &&
                    event.target.matches(".page-columns") &&
                    getComputedStyle(event.target, "::after").content !== "none" &&
                    getComputedStyle(event.target, "::after").content !== "normal";
                this.dismiss(onCover);
            },
            options,
        );
        window.addEventListener(
            "pointermove",
            (event) => {
                this.pointer = { x: event.clientX, y: event.clientY };
                this.outside = false;
                if (event.clientY > (this.input.appearance?.current.sidebarRevealWidth ?? 7)) {
                    clearTimeout(this.reveal);
                    this.reveal = undefined;
                }
                this.retreat();
            },
            options,
        );
        document.documentElement.addEventListener(
            "mouseleave",
            (event) => {
                const from = this.pointer;
                const to = { x: event.clientX, y: event.clientY };
                const x = from && from.y !== to.y ? from.x + ((to.x - from.x) * -from.y) / (to.y - from.y) : to.x;
                const onBar =
                    !!this.element && to.x >= 0 && to.x <= innerWidth && to.y >= 0 && to.y <= this.element.offsetHeight;
                this.pointer = onBar ? to : null;
                this.outside =
                    to.y < 0 && x >= -SidebarSlotModel.edgeSlack && x <= innerWidth + SidebarSlotModel.edgeSlack;
                if (this.outside && WindowFrameState.frameOf(this.input.shell).active) this.show();
                else this.retreat();
            },
            options,
        );
        return () => {
            abort.abort();
            clearTimeout(this.reveal);
            if (this.retreatFrame !== null) cancelAnimationFrame(this.retreatFrame);
            this.retreatFrame = null;
            this.flight?.cancel();
            this.flight = null;
        };
    }

    // #endregion
}
