import { EngineKind, MovePinnedExtension, type SpaceState } from "@crest/contracts";

import { LiftDistance } from "../../core/LiftDistance";
import { PointerDrag, type PointerDragSource, type PointerPlace } from "../../core/PointerDrag.svelte";
import type { Session } from "../../Session";

// #region Types

interface PinStripContext {
    readonly space: SpaceState;
    readonly live: boolean;
}

interface PinDrag {
    readonly spaceId: string;
    readonly profileId: string;
    readonly origin: number;
    readonly source: number;
    readonly slots: readonly string[];
    readonly stride: number;
}

// #endregion

/** Moves a tile along its Space's pin strip, as the Mac's BrowserPinnedExtensionActionList does. */
export class PinnedExtensionDrag implements PointerDragSource {
    // #region Static Variables

    /** A tile moves only along its strip, so only a pointer moving along it lifts one. */
    private static readonly travel = LiftDistance.across(4);

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly context: PinStripContext;
    private drag = $state.raw<PinDrag | null>(null);
    private offset = $state(0);

    /** The gesture that carries a tile. */
    public readonly pointer: PointerDrag;

    private get landing(): number {
        const drag = this.drag;
        if (!drag) return 0;
        return Math.min(drag.slots.length - 1, Math.max(0, drag.source + Math.round(this.offset / drag.stride)));
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, context: PinStripContext) {
        this.session = session;
        this.context = context;
        this.pointer = new PointerDrag(this, PinnedExtensionDrag.travel);
    }

    // #endregion

    // #region Actions - Presenting

    public carries(extensionId: string): boolean {
        const drag = this.drag;
        return !!drag && drag.slots[drag.source] === extensionId;
    }

    /** The carried tile follows the pointer, and the intervening tiles make room for it. */
    public position(extensionId: string): string | undefined {
        const drag = this.drag;
        if (!drag) return undefined;
        const index = drag.slots.indexOf(extensionId);
        const landing = this.landing;
        if (index === drag.source) return `${this.offset}px`;
        if (index > drag.source && index <= landing) return `${-drag.stride}px`;
        if (index < drag.source && index >= landing) return `${drag.stride}px`;
        return undefined;
    }

    // #endregion

    // #region Actions - Dragging

    public begin(event: PointerEvent & { currentTarget: HTMLButtonElement }): void {
        if (this.context.live) this.pointer.begin(event);
    }

    /** A tile alone on its strip has nowhere to go. */
    public canLift(pressed: HTMLElement): boolean {
        return this.tilesBeside(pressed).length > 1;
    }

    public lift(pressed: HTMLElement, start: PointerPlace): Element | null {
        const tiles = this.tilesBeside(pressed);
        const [first, second] = tiles;
        const source = tiles.findIndex((tile) => tile === pressed);
        if (!first || !second || source < 0) return null;
        const stride = second.offsetLeft - first.offsetLeft;
        if (stride <= 0) return null;
        const { id: spaceId, profileId } = this.context.space;
        this.offset = 0;
        this.drag = {
            spaceId,
            profileId,
            origin: start.x,
            source,
            slots: tiles.map((tile) => tile.dataset.extensionPin ?? ""),
            stride,
        };
        return pressed;
    }

    public follow(place: PointerPlace): void {
        if (this.drag) this.offset = place.x - this.drag.origin;
    }

    public drop(): void {
        const { drag, landing } = this;
        this.drag = null;
        const { id: spaceId, profileId } = this.context.space;
        if (
            !drag ||
            landing === drag.source ||
            !this.context.live ||
            drag.spaceId !== spaceId ||
            drag.profileId !== profileId
        )
            return;
        const extensionId = drag.slots[drag.source];
        if (!extensionId) return;
        const remaining = drag.slots.filter((id) => id !== extensionId);
        void this.session.core
            .sendQuietly(
                MovePinnedExtension({
                    spaceId,
                    engine: EngineKind.chromium,
                    extensionId,
                    beforeExtensionId: remaining[landing] ?? null,
                }),
            )
            .catch(() => undefined);
    }

    public putBack(): void {
        this.drag = null;
    }

    /** The tiles of the strip `pressed` is on, itself included, in order. */
    private tilesBeside(pressed: HTMLElement): HTMLButtonElement[] {
        return Array.from(pressed.parentElement?.querySelectorAll<HTMLButtonElement>("[data-extension-pin]") ?? []);
    }

    // #endregion
}
