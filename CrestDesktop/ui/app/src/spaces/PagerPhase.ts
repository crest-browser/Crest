import type { PagerFrame, SettleTimeline, SpacePager } from "./SpacePager";

/** The three poses in which the leaves follow a Space pager. */
export class PagerPhase {
    // #region Static Variables

    /** The selected Space and the unseen, prepared neighbors. */
    public static readonly idle = new PagerPhase("idle", true, false, (frame) => frame.originId);

    /** The strip directly follows the pointer. */
    public static readonly tracking = new PagerPhase("tracking", false, false, (frame) => PagerPhase.nearest(frame));

    /** The leaves can run ahead along the settle on the compositor. */
    public static readonly settling = new PagerPhase("settling", false, true, (frame) => frame.destinationId);

    /** The phases the pager can publish. */
    public static readonly all = [PagerPhase.idle, PagerPhase.tracking, PagerPhase.settling] as const;

    // #endregion

    // #region Variables

    /** The phase's stable name. */
    public readonly name: string;

    /** Whether the leaves stand at rest. */
    public readonly isAtRest: boolean;

    private readonly usesCompositor: boolean;

    private readonly headsFor: (frame: PagerFrame) => string | null;

    // #endregion

    // #region Constructors

    private constructor(
        name: string,
        isAtRest: boolean,
        usesCompositor: boolean,
        headsFor: (frame: PagerFrame) => string | null,
    ) {
        this.name = name;
        this.isAtRest = isAtRest;
        this.usesCompositor = usesCompositor;
        this.headsFor = headsFor;
    }

    // #endregion

    // #region Actions - Following

    /** Finds a phase by its stable name. */
    public static named(name: string): PagerPhase | undefined {
        return PagerPhase.all.find((phase) => phase.name === name);
    }

    /** Gives a leaf the sampled timeline only while the pager settles. */
    public timeline(pager: SpacePager): SettleTimeline | null {
        return this.usesCompositor ? pager.settle : null;
    }

    /**
     * The Space a frame in this phase is on its way to, as the Mac's
     * SpacePagerHeading reads a snapshot: the destination while it settles,
     * the page mostly in view while a swipe holds it, and the Space it shows
     * at rest.
     */
    public heading(frame: PagerFrame): string | null {
        return this.headsFor(frame);
    }

    /**
     * Whether chrome turns now for the heading `frame` names, which the pager
     * first named standing at `departure`. A settle's leaves run on the
     * compositor from its first frame, which goes out before the window
     * restyles for the Space it heads for, as SpaceNavigation asks the core
     * only once a slide is on screen: chrome turns once the settle has left
     * where it set off. In the other phases it turns at once.
     */
    public hasDeparted(frame: PagerFrame, departure: number): boolean {
        return !this.usesCompositor || frame.position !== departure;
    }

    /** The page nearest the frame's position, which a swipe past halfway shows more of. */
    private static nearest(frame: PagerFrame): string | null {
        const count = frame.order.length;
        if (count === 0 || !Number.isFinite(frame.position)) return frame.originId;
        const reached = Math.round(frame.position);
        const index = count > 2 ? ((reached % count) + count) % count : Math.min(count - 1, Math.max(0, reached));
        return frame.order[index] ?? frame.originId;
    }

    // #endregion
}
