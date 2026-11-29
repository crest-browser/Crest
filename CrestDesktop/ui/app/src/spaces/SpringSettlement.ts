/** Carries a swipe to rest on the critically damped spring, as SpacePagerSettlement. */
export class SpringSettlement {
    // #region Static Variables

    /** The spring's natural frequency, in radians a second: within 1% of the way in 0.28 s from rest. */
    private static readonly stiffness = 23.71;
    /** The fastest throw the spring takes on, in pages a second. */
    private static readonly fastest = 8;

    // #endregion

    // #region Variables

    private readonly end: number;
    /** How long the strip takes to settle, in seconds. */
    public readonly duration: number;
    private readonly displacement: number;
    private readonly rate: number;

    // #endregion

    // #region Constructors

    /** Configures the settlement from its start and destination. */
    public constructor(start: number, end: number, velocity: number) {
        const omega = SpringSettlement.stiffness;
        const displacement = start - end;
        let speed = Math.max(-SpringSettlement.fastest, Math.min(SpringSettlement.fastest, velocity));
        // Toward the destination no faster than ω × distance, which never overshoots.
        if (speed * displacement < 0 && Math.abs(speed) > omega * Math.abs(displacement)) {
            speed = -Math.sign(displacement) * omega * Math.abs(displacement);
        }
        this.end = end;
        this.displacement = displacement;
        this.rate = speed + omega * displacement;
        // At rest once within a thousandth of a page.
        let duration = 0;
        while (duration < 2 && Math.abs(this.offset(duration)) > 0.001) duration += 1 / 240;
        this.duration = Math.max(1 / 60, duration);
    }

    // #endregion

    // #region Actions - Sampling

    private offset(elapsed: number): number {
        return (this.displacement + this.rate * elapsed) * Math.exp(-SpringSettlement.stiffness * elapsed);
    }

    /** The strip's position after the given elapsed seconds. */
    public position(elapsed: number): number {
        return elapsed >= this.duration ? this.end : this.end + this.offset(elapsed);
    }

    // #endregion
}
