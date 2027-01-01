import { SettingsLabel, type SettingsRow, TextFormat } from "@crest/contracts";
import { motion } from "@crest/design";

import { Timed } from "../animation/Timed";
import type { SettingsPageModel } from "./SettingsPageModel";
import { SettingsResetLine } from "./SettingsResetLine";

export class SettingsRowFrameModel {
    // #region Static Variables

    private static readonly textFormat = TextFormat.shared;

    // #endregion

    // #region Variables

    private readonly page: SettingsPageModel;

    /** How the reset fades as it shows and hides, as the Mac's reset animates with `CrestMotion.surface`. */
    public get fade(): string {
        return Timed.transitionStyle("opacity", motion.surface);
    }

    // #endregion

    // #region Constructors

    /** The frame of a row of `page`, whose commits and menu go to the page. */
    public constructor(page: SettingsPageModel) {
        this.page = page;
    }

    // #endregion

    // #region Actions - Reset

    /** The reset's accessible name and help, which name the row. */
    public resetName(row: SettingsRow): string {
        return SettingsRowFrameModel.textFormat.format(SettingsLabel.resetSettingToDefault.text, [row.title]);
    }

    /** Opens `row`'s menu where the person asked for it, offering its reset while it has one, as the Mac's row does. */
    public openMenu(row: SettingsRow, event: MouseEvent): void {
        const reset = row.reset;
        if (!reset || !row.isEnabled) return;
        event.preventDefault();
        event.stopPropagation();
        void this.page.menus.present({ clientX: event.clientX, clientY: event.clientY }, [
            new SettingsResetLine(this.page, reset),
        ]);
    }

    // #endregion
}
