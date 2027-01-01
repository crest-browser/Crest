import { AppearanceNumber, SettingsAppearanceNumberTarget } from "@crest/contracts";

import type { Session } from "../../Session";
import { SettingsSlider } from "../../settings/SettingsSlider.svelte";
import { WindowSettingsCommits } from "../../settings/WindowSettingsCommits";
import type { SpaceBoardState } from "./SpaceBoardState.svelte";

/** The Space manager shares Settings' slider for the device's open animation length. */
export class SpaceBoardOptionsModel {
    // #region Variables

    private readonly session: Session;
    private readonly state: SpaceBoardState;
    private readonly slider: SettingsSlider;

    /** The number the slider sets. */
    public readonly number = AppearanceNumber.spaceManagerOpenLength;
    private readonly target = SettingsAppearanceNumberTarget({ number: this.number });

    /** Where the options button stood as it opened the flyout. */
    public anchor = $state.raw<DOMRect | null>(null);

    /** The flyout's anchor while it is open. */
    public get shownAnchor(): DOMRect | null {
        return this.state.showsOptions ? this.anchor : null;
    }

    /** The value the slider shows: the one the person picked until the core has it, else the device's. */
    public get value(): number {
        return this.slider.value(this.session.appearance.current.spaceManagerOpenLength);
    }

    /** How far along its track the value lies, which the track fills up to. */
    public get filled(): string {
        return this.slider.filled(this.number, this.value);
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, state: SpaceBoardState) {
        this.session = session;
        this.state = state;
        this.slider = new SettingsSlider({ commits: new WindowSettingsCommits(session) });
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
        this.slider.pick(this.target, value);
    }

    // #endregion
}
