import type { SettingsNumberControl, SettingsNumberTarget, SettingsPageContentAnswer } from "@crest/contracts";

import type { SettingsCommits } from "./SettingsCommits";

// #region Types

/** A form waits for its next answer. A direct device control observes the committed value immediately. */
interface SliderSource {
    readonly commits: Pick<SettingsCommits, "setNumber">;
    readonly content?: SettingsPageContentAnswer | null;
}

/** A number the person picked and what it sets, waiting to be sent. */
interface PickedNumber {
    readonly target: SettingsNumberTarget;
    readonly value: number;
}

// #endregion

/** Shows a drag immediately, sending only the latest number each frame with one edit in flight. */
export class SettingsSlider {
    // #region Variables

    private readonly page: SliderSource;
    private held = $state<number | null>(null);
    private holding = $state(false);
    private committing = $state(false);
    private settledOn = $state.raw<SettingsPageContentAnswer | null>(null);
    private waiting: PickedNumber | null = null;
    private sending = false;
    private frame: number | null = null;

    // #endregion

    // #region Constructors

    public constructor(page: SliderSource) {
        this.page = page;
    }

    // #endregion

    // #region Actions - Showing

    /**
     * The value the slider shows: the one the person holds, or let go of
     * while the page still shows the answer from before it, else the core's.
     */
    public value(current: number): number {
        const held = this.held;
        const showsHeld = this.holding || this.committing || this.page.content === this.settledOn;
        return held !== null && showsHeld ? held : current;
    }

    /** The readout of the value shown: the core's for the listed value nearest it, half an interval rounding up. */
    public readout(control: SettingsNumberControl): string {
        const value = Math.min(Math.max(this.value(control.value), control.minimum), control.maximum);
        const index = Math.round((value - control.minimum) / control.readoutInterval);
        return control.readouts[index] ?? control.readout;
    }

    /** How far along its track the value shown lies, which the track fills up to. */
    public filled(range: Pick<SettingsNumberControl, "minimum" | "maximum">, value: number): string {
        return `${(100 * (value - range.minimum)) / (range.maximum - range.minimum)}%`;
    }

    // #endregion

    // #region Actions - Dragging

    /** The person pressed the thumb or the track. */
    public grab(): void {
        this.holding = true;
    }

    /** The person moved the slider to `value`, which shows at once and is sent with the next frame. */
    public pick(target: SettingsNumberTarget, value: number): void {
        this.held = value;
        this.committing = true;
        this.waiting = { target, value };
        this.frame ??= requestAnimationFrame(() => this.flush());
    }

    /** The person let go. */
    public release(): void {
        this.holding = false;
    }

    private flush(): void {
        this.frame = null;
        const picked = this.waiting;
        if (this.sending || picked === null) return;
        this.waiting = null;
        this.sending = true;
        void this.page.commits.setNumber(picked.target, picked.value).then((accepted) => this.sent(accepted));
    }

    private sent(accepted: boolean): void {
        this.sending = false;
        if (this.waiting !== null) {
            this.frame ??= requestAnimationFrame(() => this.flush());
            return;
        }
        this.committing = false;
        this.settledOn = accepted ? (this.page.content ?? null) : null;
        if (!this.settledOn) this.held = null;
    }

    // #endregion
}
