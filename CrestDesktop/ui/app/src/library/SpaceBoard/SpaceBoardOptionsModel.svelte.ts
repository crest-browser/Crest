import { AppearanceNumber, SettingsAppearanceNumberTarget } from "@crest/contracts";

import type { Session } from "../../Session";
import { SettingsCommits } from "../../settings/SettingsCommits";
import type { SpaceBoardState } from "./SpaceBoardState.svelte";

/**
 * The Space manager's own settings, in a flyout from its bar, as the Mac's
 * `BrowserSpaceManagerOptions`: how fast the Space manager comes and goes,
 * its cards' slide and the window's crossfade into it alike, from at once
 * (Instant) to their full length (Normal), on the device's
 * `spaceManagerOpenLength`. The value the person holds shows at
 * once and is sent at most once a frame, the latest winning, as Settings'
 * sliders send theirs (`SettingsSlider`).
 */
export class SpaceBoardOptionsModel {
    // #region Variables

    private readonly session: Session;
    private readonly state: SpaceBoardState;
    private readonly commits: SettingsCommits;
    private held = $state<number | null>(null);
    private waiting: number | null = null;
    private sending = false;
    private frame: number | null = null;

    /** The number the slider sets. */
    public readonly number = AppearanceNumber.spaceManagerOpenLength;

    /** Where the options button stood as it opened the flyout. */
    public anchor = $state.raw<DOMRect | null>(null);

    /** The flyout's anchor while it is open. */
    public get shownAnchor(): DOMRect | null {
        return this.state.showsOptions ? this.anchor : null;
    }

    /** The value the slider shows: the one the person picked until the core has it, else the device's. */
    public get value(): number {
        return this.held ?? this.session.appearance.current.spaceManagerOpenLength;
    }

    /** How far along its track the value lies, which the track fills up to. */
    public get filled(): string {
        const { minimum, maximum } = this.number;
        return `${(100 * (this.value - minimum)) / (maximum - minimum)}%`;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, state: SpaceBoardState) {
        this.session = session;
        this.state = state;
        this.commits = SettingsCommits.inWindow(session);
    }

    // #endregion

    // #region Actions - Flyout

    /** Opens the flyout from `button`. */
    public open(button: HTMLElement): void {
        this.anchor = button.getBoundingClientRect();
        this.state.showsOptions = true;
    }

    public close(): void {
        this.state.showsOptions = false;
    }

    // #endregion

    // #region Actions - Picking

    /** The person moved the slider to `value`, which shows at once and is sent with the next frame. */
    public pick(value: number): void {
        this.held = value;
        this.waiting = value;
        this.frame ??= requestAnimationFrame(() => this.flush());
    }

    private flush(): void {
        this.frame = null;
        const value = this.waiting;
        if (this.sending || value === null) return;
        this.waiting = null;
        this.sending = true;
        const target = SettingsAppearanceNumberTarget({ number: this.number });
        void this.commits.setNumber(target, value).then(() => this.sent());
    }

    private sent(): void {
        this.sending = false;
        if (this.waiting !== null) {
            this.frame ??= requestAnimationFrame(() => this.flush());
            return;
        }
        this.held = null;
    }

    // #endregion
}
