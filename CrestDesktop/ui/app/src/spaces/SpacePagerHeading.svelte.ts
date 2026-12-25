import type { SpaceState } from "@crest/contracts";

import { type PagerFrame, SpacePager } from "./SpacePager";

/**
 * The Space the window's Space pager is on its way to, for chrome that stays
 * in place over it, as the Mac's SpacePagerHeading: the window's light or dark
 * reading and accent, the address field and the navigation buttons.
 *
 * A slide to a Space the person chose asks the core for it only once it has
 * landed. Chrome drawn for the Space the core shows would wear the Space it
 * leaves for the whole slide and then turn at once; drawn for this one, it
 * turns as the slide sets off, or as a swipe passes halfway, while the colors
 * of the chrome that stands over the pages blend along the slide frame by
 * frame (`ChromeLook`), as the Mac's turn on the slide's own curve.
 */
export class SpacePagerHeading {
    // #region Static Variables

    /** The heading of the pager this window's Space surfaces share. */
    public static readonly shared = new SpacePagerHeading(SpacePager.shared);

    // #endregion

    // #region Variables

    private current = $state<string | null>(null);

    /** Where the pager stood when it first named a heading chrome hasn't turned to yet. */
    private departure: number | null = null;

    /**
     * The Space the pager settles on, the one mostly in view while a swipe
     * holds it, or, at rest, the one it shows, which is the Space a slide
     * landed on until the core has shown it too.
     */
    public get spaceId(): string | null {
        return this.current;
    }

    // #endregion

    // #region Constructors

    /** Follows the pager's frames for as long as the window's document lives, as the pager does. */
    public constructor(pager: SpacePager) {
        pager.subscribeFrames((frame) => this.receive(frame));
    }

    // #endregion

    // #region Actions - Following

    /**
     * The Space chrome over `shown`, the Space the core shows, wears: the one
     * among `spaces` the pager is heading to, else `shown` itself.
     */
    public worn(shown: SpaceState, spaces: readonly SpaceState[]): SpaceState {
        const spaceId = this.spaceId;
        if (spaceId === null || spaceId === shown.id) return shown;
        return spaces.find((space) => space.id === spaceId) ?? shown;
    }

    private receive(frame: PagerFrame): void {
        const heading = frame.phase.heading(frame);
        if (heading === this.current) {
            this.departure = null;
            return;
        }
        this.departure ??= frame.position;
        if (!frame.phase.hasDeparted(frame, this.departure)) return;
        this.departure = null;
        this.current = heading;
    }

    // #endregion
}
