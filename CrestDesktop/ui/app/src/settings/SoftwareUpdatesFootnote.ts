import { useSoftwareUpdates } from "../software-update";
import type { SettingsRowFootnote } from "./SettingsControlView";

/**
 * The note under About's Software updates group, as the Mac's
 * BrowserSoftwareUpdateSettingsSection shows its channel guidance or why an
 * uninstalled copy cannot update.
 */
export class SoftwareUpdatesFootnote implements SettingsRowFootnote {
    // #region Static Variables

    private static readonly uninstalledGuidance = "Crest updates itself once it is installed.";

    // #endregion

    // #region Variables

    public get text(): string | null {
        const updates = useSoftwareUpdates();
        return updates.isEnabled ? updates.channel.guidance : SoftwareUpdatesFootnote.uninstalledGuidance;
    }

    // #endregion
}
