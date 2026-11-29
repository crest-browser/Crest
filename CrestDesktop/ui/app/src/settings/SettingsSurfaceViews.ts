import { SettingsSurface, type SettingsSurfaceVisitor, visitSettingsSurface } from "@crest/contracts";

import type { Session } from "../boot";
import { DefaultBrowserCheck } from "../default-browser";
import AppIdentitySurface from "./AppIdentitySurface.svelte";
import { DefaultBrowserFootnote } from "./DefaultBrowserFootnote";
import DefaultBrowserSurface from "./DefaultBrowserSurface.svelte";
import { LinkRoutes } from "./LinkRoutes";
import LinkRoutesSurface from "./LinkRoutesSurface.svelte";
import { SettingsControlView } from "./SettingsControlView";
import { SoftwareUpdatesFootnote } from "./SoftwareUpdatesFootnote";
import SoftwareUpdatesSurface from "./SoftwareUpdatesSurface.svelte";

/**
 * Chooses the component that draws each row the core leaves to the platform
 * (`SettingsSurface`) through the core's `SettingsSurfaceVisitor`: what
 * Windows draws for it, or, for a surface the core never offers Windows, a
 * clear failure, since arriving means a rule changed underneath the page. It
 * keeps what a surface reads while its page shows, such as the default
 * browser check and the link routes.
 */
export class SettingsSurfaceViews implements SettingsSurfaceVisitor<SettingsControlView> {
    // #region Variables

    private readonly defaultBrowserCheck: DefaultBrowserCheck;
    private readonly routes: LinkRoutes;

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.defaultBrowserCheck = new DefaultBrowserCheck(session.shell);
        this.routes = new LinkRoutes(session);
    }

    // #endregion

    // #region Actions - Surfaces

    /** The component that draws `surface`'s row, with its props. */
    public of(surface: SettingsSurface): SettingsControlView {
        return visitSettingsSurface(surface, this);
    }

    public defaultBrowser(): SettingsControlView {
        const check = this.defaultBrowserCheck;
        return SettingsControlView.row(DefaultBrowserSurface, { check }, new DefaultBrowserFootnote(check));
    }

    public translationLanguages(): SettingsControlView {
        return this.neverOffered(SettingsSurface.translationLanguages);
    }

    public pictureInPicturePreview(): SettingsControlView {
        return this.neverOffered(SettingsSurface.pictureInPicturePreview);
    }

    public tabTidying(): SettingsControlView {
        return this.neverOffered(SettingsSurface.tabTidying);
    }

    public sidebarWidgets(): SettingsControlView {
        return this.neverOffered(SettingsSurface.sidebarWidgets);
    }

    public linkRoutes(): SettingsControlView {
        return SettingsControlView.row(LinkRoutesSurface, { routes: this.routes });
    }

    public appIdentity(): SettingsControlView {
        return SettingsControlView.row(AppIdentitySurface, {});
    }

    public softwareUpdates(): SettingsControlView {
        return SettingsControlView.row(SoftwareUpdatesSurface, {}, new SoftwareUpdatesFootnote());
    }

    public releaseNotes(): SettingsControlView {
        return this.neverOffered(SettingsSurface.releaseNotes);
    }

    public dataPortability(): SettingsControlView {
        return this.neverOffered(SettingsSurface.dataPortability);
    }

    /** A surface the core never offers Windows, which arriving means a rule changed underneath the page. */
    private neverOffered(surface: SettingsSurface): never {
        throw new Error(
            `The core never offers the ${surface.name} Settings row on Windows, yet a page asked to draw it.`,
        );
    }

    // #endregion
}
