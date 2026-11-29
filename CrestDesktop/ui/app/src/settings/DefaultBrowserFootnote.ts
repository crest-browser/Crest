import { type DefaultBrowserCheck, useDefaultBrowserCheck } from "../default-browser";
import type { SettingsRowFootnote } from "./SettingsControlView";

/**
 * Why the system could not say whether Crest is the default browser, once
 * the check is done, which BrowserDefaultBrowserSection shows under its group.
 */
export class DefaultBrowserFootnote implements SettingsRowFootnote {
    // #region Variables

    private readonly check: DefaultBrowserCheck;

    public get text(): string | null {
        const check = useDefaultBrowserCheck(this.check);
        return check.isChecking ? null : check.status.message;
    }

    // #endregion

    // #region Constructors

    public constructor(check: DefaultBrowserCheck) {
        this.check = check;
    }

    // #endregion
}
