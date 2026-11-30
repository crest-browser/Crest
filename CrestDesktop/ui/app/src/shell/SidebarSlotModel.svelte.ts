import { flushSync, type Snippet, untrack } from "svelte";
import type { Attachment } from "svelte/attachments";
import { MediaQuery } from "svelte/reactivity";

import type { SpaceState } from "@crest/contracts";
import type { ShellTransport } from "@crest/core-client";
import { motion as tokens, SpringMotion } from "@crest/design";

import { PresentationPickup } from "../animation/PresentationPickup";
import { Timed } from "../animation/Timed";
import type { WindowAppearance } from "../appearance/WindowAppearance.svelte";
import { Portal } from "../Portal";
import type { SpacePaints } from "../spaces/SpacePaints.svelte";
import { CardSnapHold } from "./CardSnapHold";
import type { MenuLayer } from "./ContextMenu/MenuLayer.svelte";
import { PageResizeHold } from "./PageResizeHold";
import { PreviewState } from "./PreviewState.svelte";
import type { SidebarMotion } from "./Sidebar/WindowSidebar.svelte";
import type { SidebarDressing } from "./SidebarDressing";
import { SidebarMorphStep, type SidebarOffsets } from "./SidebarMorphStep";
import { SidebarPresentation } from "./SidebarPresentation";

// #region Types

/** The sidebar's placement, inputs and content supplied by its window. */
export interface SidebarSlotProps {
    appearance: WindowAppearance;
    /** The paint each Space wears in this window, which its banner draws. */
    paints: SpacePaints;
    presentation: SidebarPresentation;
    onPresentation: (presentation: SidebarPresentation) => void;
    /** Where the window reaches the sidebar's toggle. */
    morph: { current: SidebarMotion | null };
    /** The sidebar's width, which the docked column and the floating card share. */
    width: number;
    onResize: (width: number) => void;
    /** A resize settled on `width`, to keep for the window. */
    onResizeEnded: (width: number) => void;
    spaceId: string;
    /** The window's Spaces, whose banners the card blends between as the Space pager moves. */
    spaces: readonly SpaceState[];
    /** The window's shell, which says whether the window is the active one; none in a development browser. */
    shell: ShellTransport | null;
    /**
     * Where the window's leading edge takes the pointer: a layer after the page
     * area, since Chromium lays each box's drag area over those before it, and
     * the page area's margin moves the window.
     */
    edgeHost: HTMLElement | null;
    /** The window's menus, whose open menu keeps a floating sidebar out. */
    menuLayer: MenuLayer;
    children?: Snippet;
}

/** Reactive input from the sidebar slot and its native frame reader. */
export interface SidebarSlotInput {
    readonly current: SidebarSlotProps;
    readonly nativeFullscreen: boolean | null;
}

interface Point {
    readonly x: number;
    readonly y: number;
}

interface SidebarMorph {
    readonly step: SidebarMorphStep;
    frame: number;
}

// #endregion

/** Tracks the window edge, reveals its card and animates the sidebar, as BrowserRootModel does. */
export class SidebarSlotModel {
    // #region Static Variables

    private static readonly holdReleaseDelay = 150;
    private static readonly edgeSlack = 24;
    private static readonly revealHold = tokens.sidebarReveal.visualDuration * 1000;

    /** How far the floating card is inset from the window's edge. */
    public static readonly cardInset = 7;

    /** How far the pointer can move beside the card before it retreats. */
    public static readonly retreatMargin = 30;

    // #endregion

    // #region Variables

    private readonly input: SidebarSlotInput;

    private get props(): SidebarSlotProps {
        return this.input.current;
    }

    /** The sidebar element that moves between presentations. */
    public slot: HTMLDivElement | null = null;

    /** The strip beyond the card that still holds it out. */
    public margin = $state<HTMLDivElement | null>(null);

    /** The resize handle that counts as part of the card. */
    public grip = $state<HTMLDivElement | null>(null);

    /** The shadow laid out beside the moving card. */
    public shadow: HTMLDivElement | null = null;

    /** The reveal strip mounted on the window edge. */
    public strip = $state<HTMLDivElement | null>(null);

    /** The inset between a card and the window edge. */
    public inset = $state<HTMLDivElement | null>(null);

    private reveal: ReturnType<typeof setTimeout> | undefined;

    private letGo: ReturnType<typeof setTimeout> | undefined;

    private pointer: Point | null = null;

    private outside = false;

    private returned = 0;

    private revealing = 0;

    private resting: Point | null = null;

    private running: SidebarMorph | null = null;

    private shortcutPickup: ReturnType<typeof setTimeout> | undefined;

    private cardsHeld: (() => void) | null = null;

    private liveResize: (() => void) | null = null;

    private readonly browserFullscreen = new MediaQuery("(display-mode: fullscreen)");

    private readonly hoverAllowed = $derived.by(
        () =>
            this.props.appearance.current.revealsSidebarInFullScreen ||
            !(this.input.nativeFullscreen ?? this.browserFullscreen.current),
    );

    private morphing = $state<SidebarMorphStep | null>(null);

    private dressing = $state<SidebarDressing | null>(null);

    private morphRevision = 0;

    private readonly dressingClass = $derived.by(() => this.dressing?.cssClass ?? "");

    /** Whether a presented sidebar can be resized. */
    public get showsResizeHandle(): boolean {
        return !this.props.presentation.isCollapsed && !this.morphing;
    }

    /** Whether the reveal strip can take the pointer. */
    public get showsRevealStrip(): boolean {
        return this.props.presentation.isCollapsed && !this.morphing;
    }

    /** Whether the window is laying out the floating card and its margins. */
    public get isFloating(): boolean {
        return this.props.presentation.isFloating;
    }

    /** The resize handle's center in the window. */
    public get resizeCenter(): string {
        return this.props.presentation.resizeCenter(this.props.width, SidebarSlotModel.cardInset);
    }

    /** The width over which the pointer holds the card. */
    public get cardRegionWidth(): number {
        return SidebarSlotModel.cardInset + this.props.width + SidebarSlotModel.retreatMargin;
    }

    /** The class list for the sidebar and its current motion. */
    public get slotClass(): string {
        return `sidebar-slot ${this.props.presentation.name}${this.dressingClass}${this.morphing ? " morphing" : ""}`;
    }

    /** The card shadow's class list. */
    public get shadowClass(): string {
        return `sidebar-card-shadow ${this.props.presentation.name}${this.dressingClass}`;
    }

    // #endregion

    // #region Constructors

    /** Hooks up the card and drawer to the mounted window. */
    public constructor(input: SidebarSlotInput) {
        this.input = input;
        $effect(() => () => {
            this.cancelShortcut();
            clearTimeout(this.reveal);
            clearTimeout(this.letGo);
            if (this.running) cancelAnimationFrame(this.running.frame);
            this.cardsHeld?.();
            this.liveResize?.();
        });

        $effect(() => {
            if (!PreviewState.shared.shown)
                untrack(() => {
                    if (!this.keepsCard()) this.retreat();
                });
        });

        $effect(() => {
            const transport = this.props.shell;
            return untrack(() => {
                const moved = (event: MouseEvent): void => {
                    this.pointer = { x: event.clientX, y: event.clientY };
                    if (!this.outside) return;
                    this.outside = false;
                    this.returned = performance.now();
                    if (!this.onCard()) this.retreat();
                };
                const leftWindow = (event: MouseEvent): void => {
                    const through = this.leftThroughLeadingEdge(
                        this.pointer,
                        { x: event.clientX, y: event.clientY },
                        this.props.appearance.current.sidebarOnRight,
                    );
                    this.pointer = null;
                    if (through && this.isActive()) {
                        this.outside = true;
                        clearTimeout(this.letGo);
                        this.letGo = undefined;
                        if (this.props.presentation.isCollapsed) this.revealByPointer();
                        return;
                    }
                    clearTimeout(this.reveal);
                    this.reveal = undefined;
                    this.retreat();
                };
                const root = document.documentElement;
                document.addEventListener("mousemove", moved, true);
                root.addEventListener("mouseleave", leftWindow);
                const lostFocus = (): void => {
                    if (this.isActive()) return;
                    this.outside = false;
                    this.retreat();
                };
                const stopFrame = transport?.subscribeFrame(lostFocus);
                if (!transport) window.addEventListener("blur", lostFocus);
                return () => {
                    if (!transport) window.removeEventListener("blur", lostFocus);
                    document.removeEventListener("mousemove", moved, true);
                    root.removeEventListener("mouseleave", leftWindow);
                    stopFrame?.();
                };
            });
        });

        $effect(() => {
            const now = this.props.presentation;
            untrack(() => {
                if (now.isCollapsed) this.resting = this.pointer;
                if (!now.isFloating) {
                    clearTimeout(this.letGo);
                    this.letGo = undefined;
                }
            });
        });

        $effect(() => {
            const handle = this.props.morph;
            handle.current = this;
            return () => {
                handle.current = null;
            };
        });

        $effect(() => {
            const shown = this.dressing;
            if (!shown) return;
            const length = shown.duration(this.props.appearance.sidebarMotionFactor);
            const timer = setTimeout(() => {
                this.dressing = null;
            }, length + 50);
            return () => clearTimeout(timer);
        });
    }

    // #endregion

    // #region Actions - Pointer

    private isActive(): boolean {
        return this.props.shell ? this.props.shell.frame.active : document.hasFocus();
    }

    private held(): boolean {
        const active = document.activeElement;
        return (
            PreviewState.shared.shown !== null ||
            this.props.menuLayer.isOpen ||
            (active instanceof HTMLInputElement && !!this.slot?.contains(active))
        );
    }

    private onCard(): boolean {
        return [this.slot, this.margin, this.grip, this.inset].some((part) => part?.matches(":hover"));
    }

    private keepsCard(): boolean {
        return this.held() || this.onCard() || this.outside;
    }

    /** Lets the card retreat unless the pointer or a menu holds it out. */
    public retreat(): void {
        if (this.held() || this.running || !this.props.presentation.isFloating) return;
        const wait = Math.max(this.revealing, this.returned + SidebarSlotModel.holdReleaseDelay) - performance.now();
        if (wait > 0) {
            if (this.letGo === undefined) {
                this.letGo = setTimeout(() => {
                    this.letGo = undefined;
                    if (!this.keepsCard() && !this.running && this.props.presentation.isFloating)
                        this.props.onPresentation(SidebarPresentation.collapsed);
                }, wait);
            }
            return;
        }
        this.props.onPresentation(SidebarPresentation.collapsed);
    }

    private revealByPointer(): void {
        clearTimeout(this.reveal);
        this.reveal = undefined;
        if (!this.hoverAllowed || !this.props.presentation.isCollapsed || this.running) return;
        this.revealing = performance.now() + SidebarSlotModel.revealHold * this.props.appearance.sidebarMotionFactor;
        this.props.onPresentation(SidebarPresentation.floating);
    }

    /** Starts the hover delay for this movement on the reveal strip. */
    public reach(event: MouseEvent): void {
        const at = { x: event.clientX, y: event.clientY };
        if (this.resting) {
            if (this.resting.x === at.x && this.resting.y === at.y) return;
            this.resting = null;
        }
        if (!this.hoverAllowed || this.reveal !== undefined || !this.isActive()) return;
        this.reveal = setTimeout(() => {
            this.reveal = undefined;
            // A window put aside meanwhile keeps its sidebar away.
            if ((this.strip?.matches(":hover") || this.outside) && this.isActive()) this.revealByPointer();
        }, this.props.appearance.current.sidebarRevealDelay);
    }

    /** Lets the card retreat after the pointer leaves its surfaces. */
    public left(event: MouseEvent): void {
        // Out of the window, where it went decides.
        if (!this.props.presentation.isFloating || event.relatedTarget === null) return;
        setTimeout(() => {
            // The card's resize handle, riding its edge, counts as the card.
            if (!this.onCard()) this.retreat();
        }, 0);
    }

    private leftThroughLeadingEdge(from: Point | null, to: Point, right: boolean): boolean {
        const x = (point: Point): number => (right ? innerWidth - point.x : point.x);
        if (x(to) >= 0) return false;
        const start = from ?? to;
        const crossing = x(start) === x(to) ? to.y : start.y - (x(start) / (x(to) - x(start))) * (to.y - start.y);
        return crossing >= -SidebarSlotModel.edgeSlack && crossing <= innerHeight + SidebarSlotModel.edgeSlack;
    }

    /** Sends the window-edge surface to the native hit region's host. */
    public edgePortal(): Attachment {
        return Portal.to(() => this.props.edgeHost);
    }

    /** Cancels the reveal delay on a pointer leaving the strip within the window. */
    public leftStrip(event: MouseEvent): void {
        if (event.relatedTarget === null) return;
        clearTimeout(this.reveal);
        this.reveal = undefined;
    }

    /** Brings the card into view when the person clicks the reveal strip. */
    public openStrip(): void {
        clearTimeout(this.reveal);
        this.reveal = undefined;
        this.props.onPresentation(SidebarPresentation.floating);
    }

    // #endregion

    // #region Actions - Morphing

    private content(): HTMLElement | null {
        return this.slot?.parentElement?.querySelector<HTMLElement>(":scope > .space-content") ?? null;
    }

    private direction(): number {
        return this.props.appearance.current.sidebarOnRight ? -1 : 1;
    }

    private leading(rect: DOMRect): number {
        return this.props.appearance.current.sidebarOnRight ? innerWidth - rect.right : rect.left;
    }

    private trailing(rect: DOMRect): number {
        return this.leading(rect) + rect.width;
    }

    private setOffsets(offsets: SidebarOffsets | null, shadowBase = { x: 0, y: 0 }): void {
        const page = this.content();
        if (this.slot)
            this.slot.style.transform = offsets ? `translate(${this.direction() * offsets.x}px, ${offsets.y}px)` : "";
        if (this.shadow) {
            this.shadow.style.transform = offsets
                ? `translate(${shadowBase.x + this.direction() * offsets.x}px, ${shadowBase.y + offsets.y}px)`
                : "";
        }
        if (page) {
            const margin = offsets ? `calc(${offsets.page}px - var(--window-inset))` : "";
            page.style.marginLeft = this.props.appearance.current.sidebarOnRight ? "" : margin;
            page.style.marginRight = this.props.appearance.current.sidebarOnRight ? margin : "";
        }
    }

    private holdTransitions(holds: boolean): void {
        for (const element of [this.slot, this.shadow]) {
            if (!element) continue;
            element.style.transition = holds ? "none" : "";
            element.style.willChange = holds ? "transform" : "";
        }
        if (holds) this.liveResize ??= PageResizeHold.take();
        else {
            this.liveResize?.();
            this.liveResize = null;
        }
    }

    private stop(): void {
        const current = this.running;
        if (current) cancelAnimationFrame(current.frame);
        this.running = null;
        this.morphRevision++;
    }

    private releaseCards(): void {
        this.cardsHeld?.();
        this.cardsHeld = null;
    }

    private place(next: SidebarPresentation): void {
        this.stop();
        this.setOffsets(null);
        this.holdTransitions(false);
        this.releaseCards();
        const release = CardSnapHold.shared.take();
        flushSync(() => {
            this.morphing = null;
            this.props.onPresentation(next);
        });
        release();
    }

    private finish(revision: number, final: SidebarPresentation): void {
        this.running = null;
        flushSync(() => {
            this.morphing = null;
            this.props.onPresentation(final);
        });
        this.setOffsets(null);
        this.releaseCards();
        requestAnimationFrame(() => {
            if (this.morphRevision !== revision) return;
            this.holdTransitions(false);
            // A card put away while the pointer was on it goes once the pointer has
            // left, sliding away now that its transitions are back, and at once in
            // a window that stopped being the active one meanwhile, unless something holds it.
            if (this.props.presentation.isFloating && (!this.keepsCard() || (!this.isActive() && !this.held())))
                this.props.onPresentation(SidebarPresentation.collapsed);
        });
    }

    private begin(transition: SidebarMorphStep, began?: number): void {
        const { during, final, spring, dressing: dress, next: then } = transition;
        const element = this.slot;
        const page = this.content();
        const rows = element?.querySelector(".sidebar");
        if (!element || !page || !rows) {
            this.place(final);
            return;
        }
        // Where the sidebar and the page stand now: at rest, partway through a
        // slide of their own, or partway through another morph.
        const fromRows = rows.getBoundingClientRect();
        const fromPage = this.leading(page.getBoundingClientRect());
        const interrupted = this.running !== null;
        const wasDocked = this.props.presentation.isDocked;
        this.stop();
        const revision = this.morphRevision;
        this.holdTransitions(true);
        this.setOffsets(null);
        element.style.transform = "none";
        if (this.shadow) this.shadow.style.transform = "none";
        flushSync(() => {
            this.cardsHeld ??= CardSnapHold.shared.take();
            this.morphing = transition;
            if (dress) this.dressing = dress;
            this.props.onPresentation(during);
        });
        // Where the presentation the morph runs in lays them out.
        const natural = rows.getBoundingClientRect();
        const naturalPage = this.leading(page.getBoundingClientRect());
        const slotBox = element.getBoundingClientRect();
        const shadowBox = this.shadow?.getBoundingClientRect();
        const shadowBase = shadowBox
            ? { x: slotBox.left - shadowBox.left, y: slotBox.top - shadowBox.top }
            : { x: 0, y: 0 };
        const from: SidebarOffsets = {
            x: this.leading(fromRows) - this.leading(natural),
            y: fromRows.top - natural.top,
            page: fromPage - naturalPage,
        };
        // The page's edge at the window's full width, and beside the docked
        // sidebar: the sidebar's gap past its edge, where a full-width page
        // keeps the window's inset.
        const frame = getComputedStyle(element.parentElement ?? element);
        const gap = parseFloat(frame.getPropertyValue("--sidebar-gap")) || 0;
        const windowInset = parseFloat(frame.getPropertyValue("--window-inset")) || 0;
        const reaches = natural.width + gap - windowInset;
        const insetChange = transition.insetChange(interrupted, wasDocked, windowInset, gap);
        const to = transition.offsets(reaches, this.trailing(natural));
        const startPage = from.page + insetChange;
        const docking = transition.docksDrawer;
        const offsetsAt = (fraction: number): SidebarOffsets => {
            const page = startPage + (to.page - startPage) * fraction;
            // The native page column takes its last layout point when the drawer
            // seats. Rounding to the nearest device pixel can give it that point
            // several frames before the sidebar has finished moving.
            return {
                x: this.devicePixels(from.x + (to.x - from.x) * fraction),
                y: this.devicePixels(from.y + (to.y - from.y) * fraction),
                page: docking ? to.page - Math.ceil(to.page - page) : this.devicePixels(page),
            };
        };
        this.setOffsets(offsetsAt(0), shadowBase);
        const duration = spring.visualDuration * this.props.appearance.sidebarMotionFactor;
        if (duration === 0) {
            this.place(final);
            return;
        }
        // The dock holds its last whole-point inset a little longer than the free-moving card.
        const curve = SpringMotion.curve({ ...spring, visualDuration: duration }, docking ? 0.00075 : 0.001);
        const morph: SidebarMorph = { step: transition, frame: 0 };
        this.running = morph;
        // A step with one after it hands over once it has visibly arrived.
        const handOff = then ? duration * 1000 : Infinity;
        const step = (now: number): void => {
            if (this.morphRevision !== revision) return;
            began ??= now;
            const elapsed = Math.max(0, now - began);
            if (then && elapsed >= handOff) {
                // This frame's place, from which the next step goes on.
                this.setOffsets(offsetsAt(curve.position(elapsed / 1000)), shadowBase);
                this.begin(then, now);
                return;
            }
            if (elapsed >= curve.duration) {
                this.finish(revision, final);
                return;
            }
            this.setOffsets(offsetsAt(curve.position(elapsed / 1000)), shadowBase);
            morph.frame = requestAnimationFrame(step);
        };
        morph.frame = requestAnimationFrame(step);
    }

    private hide(keepHovered = true): void {
        if (Timed.reducesMotion() || this.props.appearance.current.sidebarSlideLength === 0) {
            this.place(keepHovered && this.keepsCard() ? SidebarPresentation.floating : SidebarPresentation.collapsed);
            return;
        }
        if (keepHovered && this.keepsCard()) this.begin(SidebarMorphStep.floatCard);
        else this.begin(SidebarMorphStep.hideDrawer);
    }

    private dock(): void {
        if (Timed.reducesMotion() || this.props.appearance.current.sidebarSlideLength === 0) {
            this.place(SidebarPresentation.docked);
            return;
        }
        // A sidebar put away comes out as the drawer. A card out over the page,
        // or on its way out or back, takes its seat as the Mac's does: the page
        // moves aside beneath the card as it comes to its floating place, then
        // the card settles into its seat, its dressing going as it does.
        const rows = this.slot?.querySelector(".sidebar")?.getBoundingClientRect();
        const away = this.running
            ? this.running.step.isDrawer
            : this.props.presentation.isCollapsed && (!rows || this.trailing(rows) <= 0);
        this.begin(away ? SidebarMorphStep.showDrawer : SidebarMorphStep.dockApproach);
    }

    private target(): SidebarPresentation {
        return this.running?.step.final ?? this.props.presentation;
    }

    private cancelShortcut(): void {
        clearTimeout(this.shortcutPickup);
        this.shortcutPickup = undefined;
    }

    private devicePixels(length: number): number {
        return Math.round(length * devicePixelRatio) / devicePixelRatio;
    }

    /** Keeps a card under the pointer or returns the sidebar to the dock. */
    public toggle(): void {
        this.cancelShortcut();
        if (this.target().isDocked) this.hide();
        else this.dock();
    }

    /** Reveals or hides the drawer after the Mac's keyboard pickup. */
    public toggleFromShortcut(): void {
        // A second shortcut during pickup cancels the first.
        if (this.shortcutPickup !== undefined) {
            this.cancelShortcut();
            return;
        }
        const hides = this.target().isDocked;
        const apply = (): void => {
            this.shortcutPickup = undefined;
            if (hides) this.hide(false);
            else this.dock();
        };
        if (this.running || Timed.reducesMotion() || this.props.appearance.current.sidebarSlideLength === 0) apply();
        else this.shortcutPickup = setTimeout(apply, PresentationPickup.drawerShortcut);
    }

    // #endregion
}
