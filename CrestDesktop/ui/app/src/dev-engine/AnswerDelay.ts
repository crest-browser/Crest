// #region Types

/** Where a delayed development session shows its delay, for the snapshot harness to hold answers mid-wait. */
interface AnswerDelayHost {
    crestAnswerDelay?: AnswerDelay;
}

// #endregion

/**
 * How long the development bridge holds back everything the core sends the
 * interface, as `answerDelay=<milliseconds>` on the interface's address asks:
 * each reply and each batch or command the core pushes arrives that much
 * later, in the order it came, so the gap a query crosses in Crest's Chromium
 * (two process hops and a turn on the browser's main thread) is visible and
 * testable outside it. Without the flag nothing waits. Crest's Chromium never
 * runs the development bridge, so the flag has no effect there.
 *
 * A delayed session shows its delay on `globalThis.crestAnswerDelay`, where
 * the snapshot harness can also hold the core's answers to queries until it
 * releases them, so a capture taken while they are in flight is the same in
 * every run.
 */
export class AnswerDelay {
    // #region Static Variables

    /** The flag on the interface's address that names the delay. */
    private static readonly flag = "answerDelay";

    /** Nothing held back, as the bridge runs without the flag. */
    public static readonly none = new AnswerDelay(0);

    // #endregion

    // #region Variables

    /** How long each reply and push waits, in milliseconds. */
    private readonly milliseconds: number;

    /** The answers held until the harness releases them, in the order they came. */
    private readonly holding: (() => void)[] = [];
    private held = false;

    /** How many answers wait to be released. */
    public get heldAnswers(): number {
        return this.holding.length;
    }

    // #endregion

    // #region Constructors

    private constructor(milliseconds: number) {
        this.milliseconds = milliseconds;
        if (milliseconds > 0) (globalThis as AnswerDelayHost).crestAnswerDelay = this;
    }

    // #endregion

    // #region Actions - Lookup

    /** The delay the flags of `address`, the interface's query, ask for, or none. */
    public static chosenBy(address: URLSearchParams): AnswerDelay {
        const milliseconds = Number(address.get(AnswerDelay.flag));
        return Number.isFinite(milliseconds) && milliseconds > 0 ? new AnswerDelay(milliseconds) : AnswerDelay.none;
    }

    // #endregion

    // #region Actions - Delivering

    /** `reply`, arriving the delay after the core gave it. */
    public async after<T>(reply: Promise<T>): Promise<T> {
        const value = await reply;
        if (this.milliseconds === 0) return value;
        return new Promise((resolve) => setTimeout(() => resolve(value), this.milliseconds));
    }

    /** `answer`, the core's answer to a query, arriving the delay after the core gave it, or later while held. */
    public async answer<T>(answer: Promise<T>): Promise<T> {
        const value = await this.after(answer);
        if (this.held) await new Promise<void>((resume) => this.holding.push(resume));
        return value;
    }

    /** Runs `deliver`, which hands on something the core pushed, the delay after it came. */
    public deliver(deliver: () => void): void {
        if (this.milliseconds === 0) {
            deliver();
            return;
        }
        setTimeout(deliver, this.milliseconds);
    }

    // #endregion

    // #region Actions - Holding

    /** Holds the core's answers to queries until `release`, as the snapshot harness does to capture mid-wait. */
    public hold(): void {
        this.held = true;
    }

    /** Lets the answers held go, in the order they came. */
    public release(): void {
        this.held = false;
        for (const resume of this.holding.splice(0)) resume();
    }

    // #endregion
}
