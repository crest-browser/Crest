import { PagerPhase } from "./PagerPhase";
import type { PagerFrame, SettleTimeline, Settling } from "./SpacePager";

/** A fixed snapshot of a settle's course and a live reading of its clock. */
export class PagerTimeline implements SettleTimeline {
    // #region Variables

    /** Names this settle across its leaves. */
    public readonly id: number;

    private readonly frame: PagerFrame;
    private readonly settling: Settling;

    /** The document time the settle began, or null while it is held. */
    public get began(): number | null {
        return this.settling.began;
    }

    /** The duration of the settle in seconds. */
    public get duration(): number {
        return this.settling.settlement.duration;
    }

    // #endregion

    // #region Constructors

    /** Captures the strip's order and pages when the settle begins. */
    public constructor(id: number, frame: PagerFrame, settling: Settling) {
        this.id = id;
        this.frame = frame;
        this.settling = settling;
    }

    // #endregion

    // #region Actions - Sampling

    /** Gives the compositor the strip's pose at the given elapsed seconds. */
    public frameAt(elapsed: number): PagerFrame {
        return { ...this.frame, phase: PagerPhase.settling, position: this.settling.settlement.position(elapsed) };
    }

    // #endregion
}
