import { tick } from "svelte";

import {
    type BrandColor,
    type Intent,
    type PaintedLook,
    type PalettePreferences,
    readBrandColor,
    readPaintedLook,
    readPalettePreferences,
    readSearchCatalogChanged,
    readSearchProvider,
    readSettingsDestination,
    readSettingsPageContentAnswer,
    ResetSearchProviders,
    type SearchCatalogChanged,
    type SearchProvider,
    type SearchProviderPreview,
    type SettingsCommit,
    SettingsDestination,
    type SettingsPageContentAnswer,
    SettingsSurface,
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
import SystemSettingsRow from "./SystemSettingsRow.svelte";

export class DesktopSettingsPage extends DefaultBrowserConnection implements SettingsPageModel {
    // #region Variables

    private about?: AboutPage;
    private blocking?: AdBlockingPage;
    private pictureRequest = 0;
    public picture = $state.raw<{ border: number; radius: number; space?: PaintedLook }>();
    private providers?: SearchProviderList;
    private catalog = $state.raw<SearchCatalogChanged | null>(null);
    private palette = $state.raw<PalettePreferences>();
    private nextID = "";
    private spaceAccent = $state.raw<BrandColor>();
    private accent?: AppearanceAccent;
    private tidy = $state.raw<{ checked: boolean; enabled: boolean; text: string }>();
    public customAccent = $state.raw<BrandColor | null>(null);
    public readonly appearance = this;
    public workspaceId = "";
    public content = $state.raw<SettingsPageContentAnswer | null>(null);
    public readonly menus = new MenuLayer();
    public readonly controls: SettingsControlViews = new SettingsControlViews(this);
    public readonly commits = new SettingsCommits(this, (change) => this.commitConfirmed(change.intent));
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
                this.blocking ??= new AdBlockingPage(
                    this,
                    async (writer) => this.reader(await this.post(this.messages.query, this.encode(writer))),
                    async (writer) => this.reader(await this.post(this.messages.preview, this.encode(writer))),
                );
                this.blocking.read(reader, id);
            }
            let revealPicture = false;
            if (destination === SettingsDestination.general) {
                this.readDefaultBrowser(reader);
                this.picture = {
                    border: reader.readDouble(),
                    radius: reader.readDouble(),
                    space: reader.readPresence() ? readPaintedLook(reader) : undefined,
                };
                const request = reader.readInt32();
                revealPicture = request > this.pictureRequest;
                if (revealPicture) this.pictureRequest = request;
            }
            if (destination === SettingsDestination.search) {
                this.workspaceId = reader.readGuid();
                this.palette = readPalettePreferences(reader);
                this.catalog = readSearchCatalogChanged(reader);
            }
            if (destination === SettingsDestination.lookAndFeel) {
                this.spaceAccent = readBrandColor(reader);
                this.customAccent = reader.readPresence() ? readBrandColor(reader) : null;
            }
            if (destination === SettingsDestination.tabs) {
                this.tidy = { checked: reader.readBool(), enabled: reader.readBool(), text: reader.readString() };
            }
            const first = !this.content;
            this.content = readSettingsPageContentAnswer(reader);
            if (revealPicture) {
                void tick().then(() =>
                    document.querySelector("[data-picture-preview]")?.closest("section")?.scrollIntoView(),
                );
            }
            if (first && !revealPicture) {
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
        const writer = new WireWriter();
        writer.writeGuid(spaceId);
        void this.post(this.messages.open, this.encode(writer));
    }

    private present(surface: SettingsSurface): void {
        const writer = new WireWriter();
        writeSettingsSurface(writer, surface);
        void this.post(this.messages.surface, this.encode(writer));
    }

    // #endregion

    // #region Actions - Edits

    public commit(change: SettingsCommit): void {
        this.commits.commit(change);
    }

    public askToRestore(): void {
        this.commitConfirmed(ResetSearchProviders());
    }

    private commitConfirmed(intent: Intent): void {
        // The Mac host presents the confirmation before it sends the edit.
        void this.send(intent).catch(() => undefined);
    }

    public async query(question: SearchProviderPreview): Promise<SearchProvider> {
        const writer = new WireWriter();
        writeSearchProviderPreview(writer, question);
        const reply = await this.post(this.messages.preview, this.encode(writer));
        const reader = this.reader(reply);
        const preview = readSearchProvider(reader);
        reader.ensureEnd();
        return preview;
    }

    // #endregion
}
