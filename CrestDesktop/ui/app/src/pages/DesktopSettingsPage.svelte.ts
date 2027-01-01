import { tick } from "svelte";

import {
    type BrandColor,
    type GeneralPageSnapshot,
    type PalettePreferences,
    readAccentPageSnapshot,
    readGeneralPageSnapshot,
    readSearchPageSnapshot,
    readSearchProvider,
    readSettingsDestination,
    readSettingsPageContentAnswer,
    readTidyPageSnapshot,
    type SearchCatalogChanged,
    type SearchProvider,
    type SearchProviderPreview,
    SettingsDestination,
    type SettingsPageContentAnswer,
    SettingsSurface,
    type TidyPageSnapshot,
    WireWriter,
    writeSearchProviderPreview,
    writeSettingsDestination,
    writeSettingsSurface,
} from "@crest/contracts";

import { AppearanceAccent } from "../settings/AppearanceAccent";
import AppearanceAccentSurface from "../settings/AppearanceAccentSurface.svelte";
import { DefaultBrowserFootnote } from "../settings/DefaultBrowserFootnote";
import DefaultBrowserSurface from "../settings/DefaultBrowserSurface.svelte";
import LinkRoutesSurface from "../settings/LinkRoutesSurface.svelte";
import PaletteSectionsSurface from "../settings/PaletteSectionsSurface.svelte";
import { SearchProviderList } from "../settings/SearchProviderList.svelte";
import SearchProvidersSurface from "../settings/SearchProvidersSurface.svelte";
import { SettingsCommits } from "../settings/SettingsCommits";
import { SettingsControlView } from "../settings/SettingsControlView";
import { SettingsControlViews } from "../settings/SettingsControlViews";
import type { SettingsPageModel } from "../settings/SettingsPageModel";
import { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import { AboutPage } from "./AboutPage";
import { AdBlockingPage } from "./AdBlockingPage.svelte";
import { DefaultBrowserConnection } from "./DefaultBrowserConnection.svelte";
import PictureInPicturePreview from "./PictureInPicturePreview.svelte";
import { ShortcutsPage } from "./ShortcutsPage.svelte";
import { SpaceSettingsPage } from "./SpaceSettingsPage.svelte";
import SystemSettingsRow from "./SystemSettingsRow.svelte";

export class DesktopSettingsPage extends DefaultBrowserConnection implements SettingsPageModel {
    // #region Variables

    private about?: AboutPage;
    private blocking?: AdBlockingPage;
    private space?: SpaceSettingsPage;
    private shortcuts?: ShortcutsPage;
    public picture = $state.raw<GeneralPageSnapshot>();
    private providers?: SearchProviderList;
    private catalog = $state.raw<SearchCatalogChanged | null>(null);
    private palette = $state.raw<PalettePreferences>();
    private nextID = "";
    private spaceAccent = $state.raw<BrandColor>();
    private accent?: AppearanceAccent;
    private tidy = $state.raw<TidyPageSnapshot>();
    public customAccent = $state.raw<BrandColor | null>(null);
    public readonly appearance = this;
    public workspaceId = "";
    public content = $state.raw<SettingsPageContentAnswer | null>(null);
    public readonly menus = new MenuLayer();
    public readonly controls: SettingsControlViews = new SettingsControlViews(this);
    public readonly commits = new SettingsCommits(this);
    public readonly surfaces = this;

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader, top, id) => {
            this.nextID = id;
            const destination = readSettingsDestination(reader);
            if (destination === SettingsDestination.about) this.about = new AboutPage(reader);
            if (destination === SettingsDestination.adBlocking) {
                this.blocking ??= new AdBlockingPage(this);
                this.blocking.read(reader, id);
            }
            if (destination === SettingsDestination.spaces) {
                this.space ??= new SpaceSettingsPage(this);
                this.space.read(reader);
            }
            if (destination === SettingsDestination.shortcuts) {
                this.shortcuts ??= new ShortcutsPage(this, top);
                this.shortcuts.read(reader);
            }
            let revealPicture = false;
            if (destination === SettingsDestination.general) {
                const picture = readGeneralPageSnapshot(reader);
                revealPicture = picture.revision > (this.picture?.revision ?? 0);
                this.status = picture.status;
                this.picture = picture;
            }
            if (destination === SettingsDestination.search) {
                const search = readSearchPageSnapshot(reader);
                this.workspaceId = search.workspaceId;
                this.palette = search.palette;
                this.catalog = search.catalog;
            }
            if (destination === SettingsDestination.lookAndFeel) {
                const accent = readAccentPageSnapshot(reader);
                this.spaceAccent = accent.space;
                this.customAccent = accent.custom;
            }
            if (destination === SettingsDestination.tabs) this.tidy = readTidyPageSnapshot(reader);
            const first = !this.content;
            this.content = readSettingsPageContentAnswer(reader);
            if (revealPicture) {
                void tick().then(() =>
                    document.querySelector("[data-picture-preview]")?.closest("section")?.scrollIntoView(),
                );
            }
            if (first && !revealPicture && !this.shortcuts) {
                void tick().then(() => window.scrollTo(0, top));
            }
        });
    }

    // #endregion

    // #region Actions - Content

    public providerID(): string {
        return this.nextID;
    }

    public searchCatalog(): SearchCatalogChanged | null {
        return this.catalog;
    }

    public remember(): void {
        void this.post(this.messages.position, window.scrollY);
    }

    public of(surface: SettingsSurface): SettingsControlView {
        const activate = (): void => this.present(surface);
        if (this.space) return this.space.view(surface);
        if (this.shortcuts && surface === SettingsSurface.shortcuts) return this.shortcuts.view(this.commits);
        if (this.blocking) return this.blocking.controls.view(surface);
        const about = this.about?.view(surface, activate);
        if (about) return about;
        if (surface === SettingsSurface.defaultBrowser) {
            return SettingsControlView.row(DefaultBrowserSurface, { check: this }, new DefaultBrowserFootnote(this));
        }
        if (surface === SettingsSurface.pictureInPicturePreview) {
            return SettingsControlView.row(PictureInPicturePreview, { page: this });
        }
        if (surface === SettingsSurface.searchProviders) {
            return SettingsControlView.unframed(SearchProvidersSurface, {
                providers: (this.providers ??= new SearchProviderList(this)),
            });
        }
        if (surface === SettingsSurface.paletteSections) {
            return SettingsControlView.row(PaletteSectionsSurface, { session: this, preferences: () => this.palette });
        }
        if (surface === SettingsSurface.appearanceAccent && this.spaceAccent) {
            const initial = this.spaceAccent;
            this.accent ??= new AppearanceAccent(this, () => this.spaceAccent ?? initial);
            return SettingsControlView.row(AppearanceAccentSurface, { accent: this.accent, page: this });
        }
        if (surface.opensMacSheet) {
            return SettingsControlView.row(SystemSettingsRow, { activate });
        }
        if (surface === SettingsSurface.tabTidying && this.tidy) {
            return SettingsControlView.row(SystemSettingsRow, { toggle: this.tidy, activate }, this.tidy);
        }
        if (surface === SettingsSurface.linkRoutes) {
            return SettingsControlView.row(LinkRoutesSurface, { page: this, sender: this, routeID: () => this.nextID });
        }
        throw new Error("Unavailable settings control.");
    }

    public open(destination: SettingsDestination): void {
        const writer = new WireWriter();
        writeSettingsDestination(writer, destination);
        void this.post(this.messages.open, this.encode(writer));
    }

    public openSpace(spaceId: string): void {
        void this.sendID(this.messages.open, spaceId);
    }

    public menu(writer: WireWriter): void {
        void this.post(this.messages.menu, this.encode(writer));
    }

    public requestLock(checked: boolean): void {
        const writer = new WireWriter();
        writer.writeBool(checked);
        void this.post(this.messages.request, this.encode(writer));
    }

    public present(surface: SettingsSurface): void {
        const writer = new WireWriter();
        writeSettingsSurface(writer, surface);
        void this.post(this.messages.surface, this.encode(writer));
    }

    // #endregion

    // #region Actions - Edits

    public async query(question: SearchProviderPreview): Promise<SearchProvider> {
        const writer = new WireWriter();
        writeSearchProviderPreview(writer, question);
        return this.exchange(this.messages.preview, writer, readSearchProvider);
    }

    // #endregion
}
