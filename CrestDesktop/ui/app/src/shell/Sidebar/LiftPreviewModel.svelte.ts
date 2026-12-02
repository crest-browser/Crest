import { untrack } from "svelte";

import { DesignLayout, DesignMotion, TabPlacement, type TabState } from "@crest/contracts";
import { layout, motion } from "@crest/design";

import { SpringAnimation } from "../../animation/SpringAnimation";
import { Timed } from "../../animation/Timed";
import { SidebarLayout } from "../SidebarLayout";
import type { Lift } from "./SidebarLift.svelte";

// #region Types

interface LiftPreviewSource {
    readonly lift: Lift;
    readonly tab: TabState | undefined;
}

// #endregion

/** Keeps the grab point fixed as BrowserTabDragPreview changes shape. */
export class LiftPreviewModel {
    // #region Variables

    private readonly source: LiftPreviewSource;

    public readonly card = $derived.by(() => !!this.source.lift.aim?.split);
    public readonly tile = $derived.by(
        () =>
            !!this.source.tab &&
            !this.card &&
            (this.source.lift.aim ? this.source.lift.aim.gap?.section : this.source.tab.placement) ===
                TabPlacement.pinned,
    );
    public readonly width = $derived.by(() =>
        this.card
            ? DesignLayout.sidebarLiftCardWidth
            : this.tile && this.source.tab?.placement !== TabPlacement.pinned
              ? DesignLayout.sidebarLiftTileSize
              : this.source.lift.width,
    );
    public readonly height = $derived.by(() =>
        this.card
            ? DesignLayout.sidebarLiftCardHeight
            : this.tile && this.source.tab?.placement !== TabPlacement.pinned
              ? DesignLayout.sidebarLiftTileSize
              : !this.tile && this.source.tab?.placement === TabPlacement.pinned
                ? layout.sidebarRowHeight
                : this.source.lift.height,
    );
    public readonly iconSize = $derived(this.card ? 32 : SidebarLayout.rowIconSize);
    public readonly pointer = $derived.by(() => `${this.source.lift.pointer.x}px ${this.source.lift.pointer.y}px`);

    // #endregion

    // #region Constructors

    public constructor(source: LiftPreviewSource) {
        this.source = source;
    }

    // #endregion

    // #region Actions - Presentation

    public attach(element: HTMLElement): void {
        const spring = new SpringAnimation(element);
        const { grab, width, height } = untrack(() => this.source.lift);
        let last = [width, height];
        const transform = ([drawnWidth, drawnHeight]: readonly number[], width: number, height: number): string =>
            `translate(${-grab.x * drawnWidth}px, ${-grab.y * drawnHeight}px) scale(${drawnWidth / width}, ${drawnHeight / height})`;
        $effect(() => {
            const { width, height } = this;
            const rise = Timed.reducesMotion() ? 1 : DesignMotion.sidebarLiftScale;
            const to = [width * rise, height * rise];
            const current = spring.sample();
            element.style.transform = transform(to, width, height);
            spring.play(
                motion.dragPreview,
                current?.pose ?? last,
                to,
                (pose) => ({ transform: transform(pose, width, height) }),
                current?.velocity,
            );
            last = to;
        });
        $effect(() => () => spring.cancel());
    }

    // #endregion
}
