import type { SettingsMenuControl, SettingsOption, SettingsSegmentedControl } from "@crest/contracts";

import type { Choice } from "./controls";
import type { SettingsPageModel } from "./SettingsPageModel";

/** Menu and segmented controls both present the core's options and commit their selections. */
export class SettingsChoice {
    // #region Variables

    protected readonly page: SettingsPageModel;

    // #endregion

    // #region Constructors

    /** The choice of a row of `page`, whose commits go to the page. */
    public constructor(page: SettingsPageModel) {
        this.page = page;
    }

    // #endregion

    // #region Actions - Choosing

    /** `control`'s options, each by its title. */
    public choicesIn(control: SettingsSegmentedControl): readonly Choice<SettingsOption | null>[] {
        return control.options.map((option) => ({ value: option, label: option.title }));
    }

    /** The option `control` has chosen, or null where the core chose none. */
    public selectedIn(control: SettingsSegmentedControl | SettingsMenuControl): SettingsOption | null {
        return control.options.find((option) => option.isSelected) ?? null;
    }

    /** Commits choosing `option`, unless it is the one chosen already. */
    public choose(option: SettingsOption | null): void {
        if (option && !option.isSelected) this.page.commits.commit(option.select);
    }

    // #endregion
}
