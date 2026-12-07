import type { SiteControlExtensionOrder } from "@crest/contracts";
import { motion } from "@crest/design";

import { SpringAnimation } from "../../animation/SpringAnimation";
import { SpecialKey } from "../../core/SpecialKey";

// #region Types

/** A tile the person pressed: its extension, the grid's spacing, and where the pointer holds it. */
interface ExtensionLift {
    readonly pointer: number;
    /**
     * The grid, which holds the pointer once the tile lifts: Svelte moves the tile itself as it passes others.
     * Its position is read as the tile moves, since the cards can scroll under a held tile.
     */
    readonly surface: HTMLElement;
    readonly tracking: AbortController;
    readonly id: string;
    readonly order: readonly string[];
    readonly tile: DOMRect;
    readonly columnGap: number;
    readonly rowGap: number;
    readonly rtl: boolean;
    /** The pointer's distance from the tile's center when it was pressed. */
    readonly grabX: number;
    readonly grabY: number;
    readonly startX: number;
    readonly startY: number;
}

/** The order a drop left, kept until the core publishes the order it made of it. */
interface LandedOrder {
    readonly ids: readonly string[];
    readonly base: SiteControlExtensionOrder;
}

/** The core's order of extensions among Site Controls' tiles, and the way to change it. */
interface ExtensionOrderSource {
    /** The order as the core last published it. */
    readonly published: SiteControlExtensionOrder;
    /** Keeps `ids` in this order, answering whether the core took it. */
    arrange(ids: readonly string[]): Promise<boolean>;
}

// #endregion

/**
 * Moves an extension tile along Site Controls' grid, as the Mac's
 * `BrowserSiteExtensionsSection` does: a tile dragged a few points lifts and
 * follows the pointer, the others making room where it would land, and
 * letting it go keeps that order. A click that ends a drag runs nothing.
 */
export class SiteExtensionDrag {
    // #region Static Variables

    /** How far a pointer moves before a tile lifts, so a sloppy click still runs it. */
    private static readonly travel = 4;

    private static readonly springs = new WeakMap<Element, SpringAnimation>();

    // #endregion

    // #region Variables

    private readonly columns: number;
    private readonly source: ExtensionOrderSource;
    private lift = $state.raw<ExtensionLift | null>(null);
    private lifted = $state(false);
    private index = $state(0);
    private x = $state(0);
    private y = $state(0);
    private landed = $state.raw<LandedOrder | null>(null);
    private suppressClick = false;
    /** Where the pointer last held a lifted tile, to keep it there when the cards scroll. */
    private pointerX = 0;
    private pointerY = 0;

    /** The order to show tiles in: the one a drop just left, until the core publishes another. */
    public get ranking(): readonly string[] {
        const { published } = this.source;
        const landed = this.landed;
        return landed && landed.base === published ? landed.ids : published.extensionIds;
    }

    /** Whether a tile is lifted out of the grid. */
    public get isDragging(): boolean {
        return this.lifted;
    }

    /** The extension a lifted tile shows, or null with none lifted. */
    public get preview(): string | null {
        return this.lifted ? (this.lift?.id ?? null) : null;
    }

    public get previewWidth(): string | undefined {
        return this.lift ? `${this.lift.tile.width}px` : undefined;
    }

    /**
     * Where the lifted tile stands over the grid, under the pointer where it
     * holds it: a `translate`, which applies outside the tile's lift scale, so
     * the scale never stretches the offset.
     */
    public get previewTranslate(): string {
        return `${this.x}px ${this.y}px`;
    }

    // #endregion

    // #region Constructors

    /**
     * Lays tiles out `columns` to a row, in the order `source` keeps. A drag
     * ends with the component that made it, so a panel that closes mid-drag
     * keeps no order.
     */
    public constructor(columns: number, source: ExtensionOrderSource) {
        this.columns = columns;
        this.source = source;
        $effect(() => () => this.cancel());
    }

    // #endregion

    // #region Actions - Order

    /** The tiles as they show now: a lifted one out of its place and into the one it would land in. */
    public shown<T extends { readonly id: string }>(tiles: readonly T[]): readonly T[] {
        const lift = this.lift;
        if (!lift || !this.lifted) return tiles;
        const from = tiles.findIndex((tile) => tile.id === lift.id);
        if (from < 0) return tiles;
        const shown = [...tiles];
        const [tile] = shown.splice(from, 1);
        shown.splice(Math.min(this.index, shown.length), 0, tile);
        return shown;
    }

    /** Whether `id`'s tile is the lifted one, whose place shows as a gap. */
    public carries(id: string): boolean {
        return this.lifted && this.lift?.id === id;
    }

    // #endregion

    // #region Actions - Dragging

    /** Holds the tile `id` the pointer pressed among `order`, to lift once the pointer moves. */
    public begin(event: PointerEvent & { currentTarget: HTMLElement }, id: string, order: readonly string[]): void {
        if (!event.isPrimary || event.button !== 0) return;
        this.cancel();
        this.suppressClick = false;
        const grid = event.currentTarget.closest<HTMLElement>("[data-site-extensions]");
        if (!grid || order.length < 2) return;
        const tile = event.currentTarget.getBoundingClientRect();
        const style = getComputedStyle(grid);
        const tracking = new AbortController();
        this.lift = {
            pointer: event.pointerId,
            surface: grid,
            tracking,
            id,
            order,
            tile,
            columnGap: Number.parseFloat(style.columnGap) || 0,
            rowGap: Number.parseFloat(style.rowGap) || 0,
            rtl: grid.matches(":dir(rtl)"),
            grabX: event.clientX - (tile.left + tile.width / 2),
            grabY: event.clientY - (tile.top + tile.height / 2),
            startX: event.clientX,
            startY: event.clientY,
        };
        this.index = order.indexOf(id);
        const options = { capture: true, signal: tracking.signal };
        // A move with the button up means the release went elsewhere, as over a page: the tile lands where it shows.
        window.addEventListener("pointermove", (move) => (move.buttons ? this.move(move) : this.settle(move)), options);
        window.addEventListener("pointerup", (release) => this.finish(release), options);
        window.addEventListener("pointercancel", (cancel) => this.cancel(cancel), options);
        window.addEventListener("keydown", (key) => this.cancelFromKey(key), options);
        // A scroll reaches a capturing listener from any element: the cards moving under a held tile.
        window.addEventListener("scroll", () => this.follow(), options);
        // Only the window's own blur: a press moves focus, and an element's blur reaches a capturing listener.
        window.addEventListener("blur", () => this.cancel(), { signal: tracking.signal });
    }

    /** Carries the lifted tile with the pointer, its place following the tile's center. */
    private move(event: PointerEvent): void {
        const lift = this.lift;
        if (!lift || lift.pointer !== event.pointerId) return;
        if (
            !this.lifted &&
            Math.hypot(event.clientX - lift.startX, event.clientY - lift.startY) < SiteExtensionDrag.travel
        )
            return;
        if (!this.lifted) lift.surface.setPointerCapture(lift.pointer);
        this.lifted = true;
        this.pointerX = event.clientX;
        this.pointerY = event.clientY;
        this.place(lift);
    }

    /** Keeps a lifted tile under the pointer, and its place under the tile, as the cards scroll. */
    private follow(): void {
        const lift = this.lift;
        if (lift && this.lifted) this.place(lift);
    }

    /** Stands the lifted tile where the pointer holds it over the grid as it is now. */
    private place(lift: ExtensionLift): void {
        const grid = lift.surface.getBoundingClientRect();
        const centerX = this.pointerX - lift.grabX - grid.left;
        const centerY = this.pointerY - lift.grabY - grid.top;
        this.x = centerX - lift.tile.width / 2;
        this.y = centerY - lift.tile.height / 2;
        const along = lift.rtl ? grid.width - centerX : centerX;
        const column = Math.min(Math.max(Math.floor(along / (lift.tile.width + lift.columnGap)), 0), this.columns - 1);
        const row = Math.max(Math.floor(centerY / (lift.tile.height + lift.rowGap)), 0);
        this.index = Math.min(Math.max(row * this.columns + column, 0), lift.order.length - 1);
    }

    /** Lets the lifted tile go where the release leaves it. */
    private finish(event: PointerEvent): void {
        if (this.lift?.pointer !== event.pointerId) return;
        this.move(event);
        this.settle(event);
    }

    /** Lands the lifted tile where it shows, keeping the order when it moved. */
    private settle(event: PointerEvent): void {
        const lift = this.lift;
        if (!lift || lift.pointer !== event.pointerId) return;
        const lifted = this.lifted;
        const order = this.shown(lift.order.map((id) => ({ id }))).map(({ id }) => id);
        this.cancel();
        if (!lifted || order.every((id, index) => id === lift.order[index])) return;
        void this.land(order);
    }

    /** Shows the drop's order at once, until the core publishes its own or refuses it. */
    private async land(order: readonly string[]): Promise<void> {
        const landed = { ids: order, base: this.source.published };
        this.landed = landed;
        const kept = await this.source.arrange(order);
        if (!kept && this.landed === landed) this.landed = null;
    }

    /** Puts a lifted tile back where it came from. */
    public cancel(event?: PointerEvent): void {
        const lift = this.lift;
        if (!lift || (event && event.pointerId !== lift.pointer)) return;
        this.suppressClick = this.lifted;
        lift.tracking.abort();
        this.lift = null;
        this.lifted = false;
        if (lift.surface.hasPointerCapture(lift.pointer)) lift.surface.releasePointerCapture(lift.pointer);
    }

    private cancelFromKey(event: KeyboardEvent): void {
        if (event.defaultPrevented || !SpecialKey.escape.matches(event)) return;
        event.preventDefault();
        event.stopPropagation();
        this.cancel();
    }

    /** The release that ended a drag must not run its tile. Keyboard activation still does. */
    public activates(event: MouseEvent): boolean {
        return event.detail === 0 || !this.suppressClick;
    }

    // #endregion

    // #region Actions - Motion

    /** Lets the tiles a lift passes slide to their new places on the drag-source spring. */
    public static reflow(node: Element, { from, to }: { from: DOMRect; to: DOMRect }): { duration: number } {
        const spring = SiteExtensionDrag.springs.get(node) ?? new SpringAnimation(node);
        SiteExtensionDrag.springs.set(node, spring);
        const current = spring.sample();
        spring.play(
            motion.dragSource,
            [from.left - to.left + (current?.pose[0] ?? 0), from.top - to.top + (current?.pose[1] ?? 0)],
            [0, 0],
            ([x, y]) => ({ translate: `${x}px ${y}px` }),
            current?.velocity,
        );
        // Svelte moves the keyed tile; the spring owns its translation.
        return { duration: 0 };
    }

    // #endregion
}
