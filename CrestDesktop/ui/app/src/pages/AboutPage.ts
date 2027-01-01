import { Catalog, SettingsSurface, TextFormat, type WireReader } from "@crest/contracts";

import AppIdentitySurface from "../settings/AppIdentitySurface.svelte";
import ReleaseNotesSurface from "../settings/ReleaseNotesSurface.svelte";
import { SettingsControlView } from "../settings/SettingsControlView";

/** The running Mac build. The host opens its release notes in the window that asked for them. */
export class AboutPage {
    // #region Variables

    private readonly version: string;
    private readonly build: string;
    private readonly identifier: string;
    private readonly icon: string;

    // #endregion

    // #region Constructors

    public constructor(reader: WireReader) {
        this.version = reader.readString();
        this.build = reader.readString();
        this.identifier = reader.readString();
        this.icon = reader.readString();
    }

    // #endregion

    // #region Actions - Presentation

    public view(surface: SettingsSurface, releaseNotes: () => void): SettingsControlView | undefined {
        if (surface === SettingsSurface.appIdentity) {
            const format = TextFormat.shared;
            return SettingsControlView.row(AppIdentitySurface, {
                version: format.format(Catalog.text("Version %@ (%@)"), [this.version, this.build]),
                details: format.format(Catalog.text("%@, build %@, bundle identifier: %@"), [
                    this.version,
                    this.build,
                    this.identifier,
                ]),
                identifier: this.identifier,
                icon: this.icon,
            });
        }
        if (surface === SettingsSurface.releaseNotes) {
            return SettingsControlView.row(ReleaseNotesSurface, { version: this.version, openCurrent: releaseNotes });
        }
        return undefined;
    }

    // #endregion
}
