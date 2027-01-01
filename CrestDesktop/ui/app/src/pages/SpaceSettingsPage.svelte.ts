import {
    readSettingsSpaceTab,
    readSpaceBrowsingSnapshot,
    readSpacePrivacySnapshot,
    SettingsSpaceTab,
    SettingsSurface,
    type SpaceBrowsingSnapshot,
    type SpacePrivacySnapshot,
    type WireReader,
    WireWriter,
    writeSpacePermissionMenuRequest,
} from "@crest/contracts";

import DownloadLocationSurface from "../settings/DownloadLocationSurface.svelte";
import { SavedSitePermissions } from "../settings/SavedSitePermissions.svelte";
import SavedSitePermissionsSurface from "../settings/SavedSitePermissionsSurface.svelte";
import type { SettingsCommits } from "../settings/SettingsCommits";
import { SettingsControlView } from "../settings/SettingsControlView";
import { SpaceDownloadFolder } from "../settings/SpaceDownloadFolder";
import SpaceLockSurface from "../settings/SpaceLockSurface.svelte";
import SystemSettingsRow from "./SystemSettingsRow.svelte";

// #region Types

interface SpaceSettingsHost {
    readonly commits: SettingsCommits;
    present(surface: SettingsSurface): void;
    menu(writer: WireWriter): void;
    requestLock(checked: boolean): void;
}

// #endregion

/** The Space's native controls. The form and its edits come from the same core page as the desktop shell's. */
export class SpaceSettingsPage {
    // #region Variables

    private readonly host: SpaceSettingsHost;
    private location?: SpaceDownloadFolder;
    private readonly permissions: SavedSitePermissions;
    private browsing = $state.raw<SpaceBrowsingSnapshot>();
    private privacy = $state.raw<SpacePrivacySnapshot>();

    // #endregion

    // #region Constructors

    public constructor(host: SpaceSettingsHost) {
        this.host = host;
        this.permissions = new SavedSitePermissions(
            () => this.privacy?.records ?? [],
            (record, button) => {
                const bounds = button.getBoundingClientRect();
                const writer = new WireWriter();
                writeSpacePermissionMenuRequest(writer, { recordId: record.id, x: bounds.left, y: bounds.bottom });
                host.menu(writer);
            },
        );
    }

    // #endregion

    // #region Actions - Content

    public read(reader: WireReader): void {
        const tab = readSettingsSpaceTab(reader);
        if (tab === SettingsSpaceTab.browsing) {
            this.browsing = readSpaceBrowsingSnapshot(reader);
            return;
        }
        if (tab !== SettingsSpaceTab.privacy) throw new Error("Unavailable Space settings tab.");
        this.privacy = readSpacePrivacySnapshot(reader);
    }

    public view(surface: SettingsSurface): SettingsControlView {
        const activate = (): void => this.host.present(surface);
        if (surface === SettingsSurface.downloadLocation && this.browsing) {
            const space = this.browsing;
            this.location ??= new SpaceDownloadFolder(
                this.host.commits,
                () => space.spaceId,
                () => this.browsing?.folderName ?? null,
                activate,
            );
            return SettingsControlView.row(
                DownloadLocationSurface,
                { location: this.location },
                { text: this.browsing.folderError },
            );
        }
        if (surface === SettingsSurface.spaceLock && this.privacy) {
            const lock = this.privacy;
            return SettingsControlView.row(SpaceLockSurface, {
                lock: {
                    title: lock.lockTitle,
                    isOn: lock.requiresAuthentication,
                    isUpdating: lock.updating,
                    isDisabled: lock.updating,
                    toggle: () => this.host.requestLock(!lock.requiresAuthentication),
                },
            });
        }
        if (surface === SettingsSurface.savedSitePermissions) {
            return SettingsControlView.row(SavedSitePermissionsSurface, { permissions: this.permissions });
        }
        if (surface === SettingsSurface.websiteData || surface === SettingsSurface.clearBrowsingData) {
            return SettingsControlView.row(SystemSettingsRow, { activate });
        }
        throw new Error("Unavailable Space settings control.");
    }

    // #endregion
}
