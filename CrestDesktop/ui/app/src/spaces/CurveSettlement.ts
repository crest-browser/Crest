/** The Mac SpacePagerSettlement curve over 0.28 seconds per page. */
export class CurveSettlement {
    // #region Static Variables

    private static readonly pageDuration = 0.28;

    // #endregion

    // #region Variables

    private readonly start: number;
    private readonly end: number;
    /** How long the strip takes to settle, in seconds. */
    public readonly duration: number;

    // #endregion

    // #region Constructors

    /** Configures the settlement from its start and destination. */
    public constructor(start: number, end: number) {
        this.start = start;
        this.end = end;
        this.duration = CurveSettlement.pageDuration * Math.max(1, Math.abs(end - start));
    }

    // #endregion

    // #region Actions - Sampling

    /** The strip's position after the given elapsed seconds. */
    public position(elapsed: number): number {
        const progress = Math.min(1, Math.max(0, elapsed / this.duration));
        return this.start + (this.end - this.start) * this.curve(progress);
    }

    /** cubic-bezier(0.27, 1, 0.18, 1), the Mac's measured curve, by bisecting its parameter. */
    private curve(x: number): number {
        const bezier = (t: number, first: number, second: number): number => {
            const u = 1 - t;
            return 3 * u * u * t * first + 3 * u * t * t * second + t * t * t;
        };
        let low = 0;
        let high = 1;
        for (let index = 0; index < 32; index++) {
            const t = (low + high) / 2;
            if (bezier(t, 0.27, 0.18) < x) low = t;
            else high = t;
        }
        return bezier((low + high) / 2, 1, 1);
    }

    // #endregion
}
