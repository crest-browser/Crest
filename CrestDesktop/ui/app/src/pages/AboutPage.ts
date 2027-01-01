import {
    type AboutPageSnapshot,
    Catalog,
    readAboutPageSnapshot,
    SettingsSurface,
    TextFormat,
    type WireReader,
} from "@crest/contracts";

import AppIdentitySurface from "../settings/AppIdentitySurface.svelte";
import ReleaseNotesSurface from "../settings/ReleaseNotesSurface.svelte";
import { SettingsControlView } from "../settings/SettingsControlView";

/** The running Mac build. The host opens its release notes in the window that asked for them. */
export class AboutPage {
    // #region Variables

    private readonly info: AboutPageSnapshot;

    // #endregion

    // #region Constructors

    public constructor(reader: WireReader) {
        this.info = readAboutPageSnapshot(reader);
    }

    // #endregion

    // #region Actions - Presentation

    public view(surface: SettingsSurface, releaseNotes: () => void): SettingsControlView | undefined {
        if (surface === SettingsSurface.appIdentity) {
            const format = TextFormat.shared;
            return SettingsControlView.row(AppIdentitySurface, {
                version: format.format(Catalog.text("Version %@ (%@)"), [this.info.version, this.info.build]),
                details: format.format(Catalog.text("%@, build %@, bundle identifier: %@"), [
                    this.info.version,
                    this.info.build,
                    this.info.identifier,
                ]),
                identifier: this.info.identifier,
                icon: this.info.icon,
            });
        }
        if (surface === SettingsSurface.releaseNotes) {
            return SettingsControlView.row(ReleaseNotesSurface, {
                version: this.info.version,
                openCurrent: releaseNotes,
            });
        }
        return undefined;
    }

    // #endregion
}
