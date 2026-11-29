import type { SettingsMenuControl, SettingsOption } from "@crest/contracts";

import type { SettingsPageModel } from "./SettingsPageModel.svelte";

// #region Types

/** One option of the menu, under the value its list item carries, which is its place in the menu. */
export interface SettingsMenuEntry {
    readonly value: string;
    readonly option: SettingsOption;
}

// #endregion

/**
 * A row's menu of options as the core answered it (`SettingsMenuControl`):
 * the option chosen now, which the menu always shows, and choosing another,
 * which commits what the core says choosing it commits. A choice the core
 * refuses leaves the menu on the option the core still has chosen.
 */
export class SettingsMenuChoice {
    // #region Variables

    private readonly control: SettingsMenuControl;
    private readonly page: SettingsPageModel;

    /** Every option, in the core's order. */
    public readonly entries: readonly SettingsMenuEntry[];

    /** The option chosen now, or null where the core chose none. */
    public get selected(): SettingsOption | null {
        return this.control.options.find((option) => option.isSelected) ?? null;
    }

    /** The value of the option chosen now, or nothing where none is chosen. */
    public get value(): string {
        return this.entries.find((entry) => entry.option.isSelected)?.value ?? "";
    }

    // #endregion

    // #region Constructors

    public constructor(control: SettingsMenuControl, page: SettingsPageModel) {
        this.control = control;
        this.page = page;
        this.entries = control.options.map((option, index) => ({ value: String(index), option }));
    }

    // #endregion

    // #region Actions - Choosing

    /** Commits choosing the option `value` names, unless it is the one chosen already. */
    public choose(value: string): void {
        const option = this.control.options[Number(value)];
        if (option && !option.isSelected) this.page.commit(option.select);
    }

    // #endregion
}
