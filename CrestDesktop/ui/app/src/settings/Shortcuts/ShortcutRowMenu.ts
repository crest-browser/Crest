import {
    ChooseShortcutPreference,
    ChooseShortcutRepeat,
    MenuLabel,
    MenuSectionHeaderRow,
    MenuSeparatorRow,
    MenuSubmenuRow,
    SettingsLabel,
    type ShortcutBinding,
    ShortcutPreference,
    SymbolMenuIcon,
} from "@crest/contracts";

import { InertLine } from "../../shell/ContextMenu/InertLine";
import type { MenuLine } from "../../shell/ContextMenu/MenuLine";
import MenuSectionHeaderRowView from "../../shell/ContextMenu/MenuSectionHeaderRowView.svelte";
import MenuSeparatorRowView from "../../shell/ContextMenu/MenuSeparatorRowView.svelte";
import MenuSubmenuRowView from "../../shell/ContextMenu/MenuSubmenuRowView.svelte";
import { MenuView } from "../../shell/ContextMenu/MenuView";
import { SubmenuLine } from "../../shell/ContextMenu/SubmenuLine";
import { CommandShortcutSubject } from "./CommandShortcutSubject";
import { ShortcutActionLine } from "./ShortcutActionLine";
import type { ShortcutSettingsRow } from "./ShortcutSettingsRow";
import type { ShortcutsModel } from "./ShortcutsModel.svelte";

/** What else a person can do with a row's keys, as the Mac's `BrowserShortcutRowMenu`. */
export class ShortcutRowMenu {
    // #region Variables

    private readonly model: ShortcutsModel;
    private readonly row: ShortcutSettingsRow;
    /** The commands the row stands for, a target's numbers in their order. */
    private readonly bindings: readonly ShortcutBinding[];

    // #endregion

    // #region Constructors

    public constructor(model: ShortcutsModel, row: ShortcutSettingsRow, bindings: readonly ShortcutBinding[]) {
        this.model = model;
        this.row = row;
        this.bindings = bindings;
    }

    // #endregion

    // #region Actions - Lines

    public lines(): readonly MenuLine[] {
        return [...this.numbers(), ...this.keys(), this.separator(), this.repeat(), ...this.preferences()];
    }

    /** Each number of the row with its own keys, which picking it changes. */
    private numbers(): readonly MenuLine[] {
        if (this.bindings.length < 2) return [];
        const title = SettingsLabel.changeOneNumber.text;
        const row = MenuSubmenuRow({ title, icon: SymbolMenuIcon({ symbol: "number" }), items: [], isEnabled: true });
        const lines = this.bindings.map(({ command, keys }) => {
            const action = { title: command.title, symbol: command.symbol, keys, showsKeys: true };
            return new ShortcutActionLine(action, () =>
                this.model.beginRecording(new CommandShortcutSubject(command), this.row.id),
            );
        });
        return [new SubmenuLine(MenuView.row(MenuSubmenuRowView, { row }), title, true, lines)];
    }

    private keys(): readonly MenuLine[] {
        const { model, row } = this;
        const clear = { title: MenuLabel.clearShortcut.text, symbol: "delete.left", isEnabled: row.hasKeys };
        const reset = {
            title: MenuLabel.resetToDefault.text,
            symbol: "arrow.counterclockwise",
            isEnabled: row.isCustomized,
        };
        return [
            new ShortcutActionLine(clear, () => model.clear(row)),
            new ShortcutActionLine(reset, () => model.reset(row)),
        ];
    }

    private repeat(): MenuLine {
        const isOn = this.bindings.every((binding) => binding.repeatsWhileHeld);
        return new ShortcutActionLine({ title: SettingsLabel.repeatWhileHeld.text, symbol: "repeat", isOn }, () => {
            for (const { command } of this.bindings) {
                this.model.change(ChooseShortcutRepeat({ command, repeatsWhileHeld: !isOn }));
            }
        });
    }

    /** Who answers the keys on a page that uses them too, none checked where the numbers of a row disagree. */
    private preferences(): readonly MenuLine[] {
        const choosing = this.bindings.filter((binding) => binding.choosesPreference);
        if (choosing.length === 0) return [];
        const title = MenuLabel.whenWebsiteUsesTheseKeys.text;
        const header = new InertLine(
            MenuView.row(MenuSectionHeaderRowView, { row: MenuSectionHeaderRow({ title }) }),
            title,
        );
        const choices = ShortcutPreference.all.map((preference) => {
            const isOn = this.bindings.every((binding) => binding.preference === preference);
            const choice = { title: preference.title, symbol: preference.symbol, isOn, isExclusive: true };
            return new ShortcutActionLine(choice, () => {
                for (const { command } of choosing)
                    this.model.change(ChooseShortcutPreference({ command, preference }));
            });
        });
        return [this.separator(), header, ...choices];
    }

    private separator(): MenuLine {
        return new InertLine(MenuView.row(MenuSeparatorRowView, { row: MenuSeparatorRow() }), "");
    }

    // #endregion
}
