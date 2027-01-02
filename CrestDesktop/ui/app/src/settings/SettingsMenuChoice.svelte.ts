import type { SettingsMenuControl } from "@crest/contracts";

import { SpecialKey } from "../core/SpecialKey";
import { SettingsChoice } from "./SettingsChoice";
import { SettingsOptionLine } from "./SettingsOptionLine";

/** Opens the current options on the window's menu layer, restoring focus to the button on close. */
export class SettingsMenuChoice extends SettingsChoice {
    // #region Static Variables

    /** How far under the button the menu opens, as the pop-up's menu did. */
    private static readonly gap = 4;

    // #endregion

    // #region Variables

    private open = $state(false);

    /** Whether the menu shows, which the button tells assistive technologies. */
    public get isOpen(): boolean {
        return this.open;
    }

    // #endregion

    // #region Actions - Menu

    /** Opens `control`'s options below `button`, ending at its trailing edge, and answers once the menu has gone. */
    public async present(button: HTMLElement, control: SettingsMenuControl): Promise<void> {
        const bounds = button.getBoundingClientRect();
        const options = control.options;
        const lines = options.map((option) => new SettingsOptionLine(this, option));
        this.open = true;
        try {
            await this.page.menus.present(
                { clientX: bounds.right, clientY: bounds.bottom + SettingsMenuChoice.gap, endsAtPoint: true },
                lines,
                options.findIndex((option) => option.isSelected),
            );
        } finally {
            this.open = false;
        }
    }

    /** The down arrow on the button opens `control`'s menu, as Space and Return do by pressing it. */
    public press(event: KeyboardEvent & { currentTarget: HTMLElement }, control: SettingsMenuControl): void {
        if (!SpecialKey.downArrow.matches(event)) return;
        event.preventDefault();
        void this.present(event.currentTarget, control);
    }

    // #endregion
}
