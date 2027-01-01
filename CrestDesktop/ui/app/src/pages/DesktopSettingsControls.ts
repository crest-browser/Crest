import {
    type BrandColor,
    Catalog,
    type PalettePreferences,
    SettingsSurface,
    type SettingsSurfaceControl,
    TextFormat,
    WireWriter,
    writeSpacePermissionMenuRequest,
} from "@crest/contracts";

import AppIdentitySurface from "../settings/AppIdentitySurface.svelte";
import type { DefaultBrowserStatus } from "../settings/DefaultBrowserCheck.svelte";
import DownloadLocationSurface from "../settings/DownloadLocationSurface.svelte";
import type { FilterListsModel } from "../settings/FilterListsModel";
import ReleaseNotesSurface from "../settings/ReleaseNotesSurface.svelte";
import { SavedSitePermissions } from "../settings/SavedSitePermissions.svelte";
import SavedSitePermissionsSurface from "../settings/SavedSitePermissionsSurface.svelte";
import { SettingsControlView } from "../settings/SettingsControlView";
import { SettingsControlViews } from "../settings/SettingsControlViews";
import ShortcutsSurface from "../settings/Shortcuts/ShortcutsSurface.svelte";
import { SpaceDownloadFolder } from "../settings/SpaceDownloadFolder";
import SpaceLockSurface from "../settings/SpaceLockSurface.svelte";
import type { DesktopSettingsPage } from "./DesktopSettingsPage.svelte";
import PictureInPicturePreview from "./PictureInPicturePreview.svelte";
import SystemSettingsRow from "./SystemSettingsRow.svelte";

/** The embedded Mac host keeps system prompts and Space data in native controls. */
export class DesktopSettingsControls extends SettingsControlViews {
    // #region Variables

    private readonly host: DesktopSettingsPage;
    private location?: SpaceDownloadFolder;
    private permissions?: SavedSitePermissions;

    protected get check(): DefaultBrowserStatus {
        return this.host;
    }

    protected get filters(): FilterListsModel {
        if (!this.host.blocking) throw new Error("Unavailable Ad Blocking settings.");
        return this.host.blocking.controls;
    }

    // #endregion

    // #region Constructors

    public constructor(host: DesktopSettingsPage) {
        super(host, host);
        this.host = host;
    }

    // #endregion

    // #region Actions - Content

    protected identifier(): string {
        return this.host.nextID;
    }

    protected preferences(): PalettePreferences | undefined {
        return this.host.palette;
    }

    protected spaceAccent(): BrandColor {
        return this.host.spaceAccent ?? this.unavailable(SettingsSurface.appearanceAccent);
    }

    public override settingsSurfaceControl(control: SettingsSurfaceControl): SettingsControlView {
        const { surface } = control;
        if (surface.opensMacSheet) return this.native(surface);
        return super.settingsSurfaceControl(control);
    }

    private native(surface: SettingsSurface): SettingsControlView {
        if (!surface.opensMacSheet && !this.host.privacy) return this.unavailable(surface);
        return SettingsControlView.row(SystemSettingsRow, { activate: () => this.host.present(surface) });
    }

    public override pictureInPicturePreview(): SettingsControlView {
        return SettingsControlView.row(PictureInPicturePreview, { page: this.host });
    }

    public override tabTidying(): SettingsControlView {
        const surface = SettingsSurface.tabTidying;
        const toggle = this.host.tidy ?? this.unavailable(surface);
        return SettingsControlView.row(
            SystemSettingsRow,
            { toggle, activate: () => this.host.present(surface) },
            () => toggle.text,
        );
    }

    public appIdentity(): SettingsControlView {
        const info = this.host.about ?? this.unavailable(SettingsSurface.appIdentity);
        const format = TextFormat.shared;
        return SettingsControlView.row(AppIdentitySurface, {
            version: format.format(Catalog.text("Version %@ (%@)"), [info.version, info.build]),
            details: format.format(Catalog.text("%@, build %@, bundle identifier: %@"), [
                info.version,
                info.build,
                info.identifier,
            ]),
            identifier: info.identifier,
            icon: info.icon,
        });
    }

    public releaseNotes(): SettingsControlView {
        const info = this.host.about ?? this.unavailable(SettingsSurface.releaseNotes);
        return SettingsControlView.row(ReleaseNotesSurface, {
            version: info.version,
            openCurrent: () => this.host.present(SettingsSurface.releaseNotes),
        });
    }

    public shortcuts(): SettingsControlView {
        const session = this.host.shortcuts ?? this.unavailable(SettingsSurface.shortcuts);
        return SettingsControlView.unframed(ShortcutsSurface, { session, menus: session, commits: this.host.commits });
    }

    // #endregion

    // #region Actions - Space

    public downloadLocation(): SettingsControlView {
        const space = this.host.downloads ?? this.unavailable(SettingsSurface.downloadLocation);
        this.location ??= new SpaceDownloadFolder(
            this.host.commits,
            () => space.spaceId,
            () => this.host.downloads?.folderName ?? null,
            () => this.host.present(SettingsSurface.downloadLocation),
        );
        return SettingsControlView.row(
            DownloadLocationSurface,
            { location: this.location },
            () => this.host.downloads?.folderError ?? null,
        );
    }

    public spaceLock(): SettingsControlView {
        const lock = this.host.privacy ?? this.unavailable(SettingsSurface.spaceLock);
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

    public savedSitePermissions(): SettingsControlView {
        if (!this.host.privacy) return this.unavailable(SettingsSurface.savedSitePermissions);
        this.permissions ??= new SavedSitePermissions(
            () => this.host.privacy?.records ?? [],
            (record, button) => {
                const bounds = button.getBoundingClientRect();
                const writer = new WireWriter();
                writeSpacePermissionMenuRequest(writer, { recordId: record.id, x: bounds.left, y: bounds.bottom });
                this.host.menu(writer);
            },
        );
        return SettingsControlView.row(SavedSitePermissionsSurface, { permissions: this.permissions });
    }

    public websiteData(): SettingsControlView {
        return this.native(SettingsSurface.websiteData);
    }

    public clearBrowsingData(): SettingsControlView {
        return this.native(SettingsSurface.clearBrowsingData);
    }

    // #endregion
}
