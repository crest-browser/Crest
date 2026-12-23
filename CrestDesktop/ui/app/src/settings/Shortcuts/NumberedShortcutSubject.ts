import {
    AssignNumberedShortcuts,
    type Intent,
    type KeyCombination,
    type NumberedSelectionTarget,
    ResetNumberedShortcuts,
    SettingsLabel,
    type ShortcutBinding,
    UnassignNumberedShortcuts,
} from "@crest/contracts";

import { ShortcutSubject } from "./ShortcutSubject";

/** Every number of a target, such as Select Tab 1–9, which share the keys held with their digits. */
export class NumberedShortcutSubject extends ShortcutSubject {
    // #region Static Variables

    private static readonly digit = /^[1-9]$/;

    // #endregion

    // #region Variables

    private readonly target: NumberedSelectionTarget;

    public get title(): string {
        return this.target.title;
    }

    public get keysPrompt(): SettingsLabel {
        return SettingsLabel.pressNumber;
    }

    public get usableKeys(): SettingsLabel {
        return SettingsLabel.usableShortcutNumbers;
    }

    public get clearing(): Intent {
        return UnassignNumberedShortcuts({ target: this.target });
    }

    // #endregion

    // #region Constructors

    public constructor(target: NumberedSelectionTarget) {
        super();
        this.target = target;
    }

    // #endregion

    // #region Actions - Shortcuts

    public bindingsIn(bindings: readonly ShortcutBinding[]): readonly ShortcutBinding[] {
        return bindings
            .filter((binding) => binding.command.selects === this.target)
            .sort((left, right) => (left.command.number ?? 0) - (right.command.number ?? 0));
    }

    /** The number pressed stands for all of them, so only the keys held with it matter. */
    public assigning(keys: KeyCombination, takesKeys: boolean): Intent | null {
        if (keys.isSpecialKey || !NumberedShortcutSubject.digit.test(keys.key)) return null;
        return AssignNumberedShortcuts({ target: this.target, modifiers: keys.modifiers, takesKeys });
    }

    public resetting(takesKeys: boolean): Intent {
        return ResetNumberedShortcuts({ target: this.target, takesKeys });
    }

    // #endregion
}
