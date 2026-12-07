import { untrack } from "svelte";

import { motion } from "@crest/design";

import { Timed } from "../../animation/Timed";

// #region Types

interface LibrarySlideSource {
    /** Whether the Library takes the place of the page's tabs. */
    readonly opens: boolean;
    /** Whether the page is the one the window shows, which slides; a page beside it settles. */
    readonly live: boolean;
}

// #endregion

/**
 * The strip a sidebar page's tabs and Library lie on side by side, as the
 * Mac's `SpaceSidebarContent` lays them on its `SpaceSidebarStrip`: the
 * Library slides in from the far edge as the tabs slide out toward the near
 * one, on the Space pager's motion. It holds both panes while it moves and
 * lets go of the one it left once it is still. A page beside the shown one
 * is not in view to slide, so it settles where its lists stand.
 */
export class LibrarySlideModel {
    // #region Variables

    private readonly source: LibrarySlideSource;
    private slide: Animation | null = null;
    private opened: boolean;

    /** The strip both panes lie on, which moves between them. */
    public track = $state<HTMLElement>();

    /** The pane the strip rests on: 0 for the tabs, 1 for the Library. */
    public lane = $state(0);

    /** Whether the strip holds the tabs, which it lets go once the Library covers them. */
    public holdsTabs = $state(true);

    /** Whether the strip holds the Library, which it lets go once the tabs cover it. */
    public holdsLibrary = $state(false);

    /** Whether the Library takes the page's place, so the tabs take nothing while it does. */
    public get opens(): boolean {
        return this.source.opens;
    }

    // #endregion

    // #region Constructors

    /** The strip of a page whose Library opens as `source` says; it starts where the page's lists stand. */
    public constructor(source: LibrarySlideSource) {
        this.source = source;
        this.opened = untrack(() => source.opens);
        this.settle();
        $effect(() => {
            const opens = this.source.opens;
            untrack(() => this.move(opens));
        });
        $effect(() => () => this.slide?.cancel());
    }

    // #endregion

    // #region Actions - Sliding

    /** Slides the strip to the Library or back to the tabs, from wherever a slide the other way left it. */
    private move(opens: boolean): void {
        if (opens === this.opened) return;
        const from = this.position();
        this.slide?.cancel();
        this.slide = null;
        this.opened = opens;
        const track = this.track;
        if (!this.source.live || !track || Timed.reducesMotion()) {
            this.settle();
            return;
        }
        this.lane = opens ? 1 : 0;
        this.holdsTabs = true;
        this.holdsLibrary = true;
        const toward = track.matches(":dir(rtl)") ? 1 : -1;
        const { duration, css } = Timed.of(motion.spaceSwipe);
        const slide = track.animate(
            [
                { transform: `translateX(${toward * from * 100}%)` },
                { transform: `translateX(${toward * this.lane * 100}%)` },
            ],
            { duration, easing: css, fill: "backwards" },
        );
        this.slide = slide;
        slide.onfinish = () => {
            // A slide the other way may have begun since.
            if (this.slide !== slide) return;
            this.slide = null;
            this.settle();
        };
    }

    /** Lays the strip where the page's lists stand, holding only the pane it shows. */
    private settle(): void {
        this.lane = this.opened ? 1 : 0;
        this.holdsTabs = !this.opened;
        this.holdsLibrary = this.opened;
    }

    /** How far the strip stands from the tabs toward the Library, mid-slide or at rest. */
    private position(): number {
        const track = this.track;
        if (!this.slide || !track || track.clientWidth === 0) return this.lane;
        const offset = new DOMMatrixReadOnly(getComputedStyle(track).transform).m41;
        return Math.min(1, Math.max(0, Math.abs(offset) / track.clientWidth));
    }

    // #endregion
}
