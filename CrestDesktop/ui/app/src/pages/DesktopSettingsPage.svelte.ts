import { tick } from "svelte";

import {
    type AppearanceAccentSettingsReading,
    type AppIdentitySettingsReading,
    type BrandColor,
    type DefaultBrowserSettingsReading,
    type PalettePreferences,
    performSettingsReading,
    type PictureInPictureSettingsReading,
    readSearchProvider,
    readSettingsDestination,
    readSettingsPageContentAnswer,
    readSettingsPageReadings,
    type SearchCatalogChanged,
    type SearchProvider,
    type SearchProviderPreview,
    type SearchSettingsReading,
    SettingsDestination,
    type SettingsPageContentAnswer,
    type SettingsReadingPerformer,
    type SettingsSurface,
    type SpaceDownloadsSettingsReading,
    type SpacePrivacySettingsReading,
    type TabTidyingSettingsReading,
    WireWriter,
    writeSearchProviderPreview,
    writeSettingsDestination,
    writeSettingsSurface,
} from "@crest/contracts";

import { SettingsCommits } from "../settings/SettingsCommits";
import type { SettingsPageModel } from "../settings/SettingsPageModel";
import { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import { AdBlockingPage } from "./AdBlockingPage.svelte";
import { DefaultBrowserConnection } from "./DefaultBrowserConnection.svelte";
import { DesktopSettingsControls } from "./DesktopSettingsControls";
import { ShortcutsPage } from "./ShortcutsPage.svelte";

export class DesktopSettingsPage
    extends DefaultBrowserConnection
    implements SettingsPageModel, SettingsReadingPerformer
{
    // #region Variables

    public about?: AppIdentitySettingsReading;
    public blocking?: AdBlockingPage;
    public downloads = $state.raw<SpaceDownloadsSettingsReading>();
    public privacy = $state.raw<SpacePrivacySettingsReading>();
    public shortcuts?: ShortcutsPage;
    public picture = $state.raw<PictureInPictureSettingsReading>();
    private catalog = $state.raw<SearchCatalogChanged | null>(null);
    public palette = $state.raw<PalettePreferences>();
    public nextID = "";
    public spaceAccent = $state.raw<BrandColor>();
    public tidy = $state.raw<TabTidyingSettingsReading>();
    public customAccent = $state.raw<BrandColor | null>(null);
    public readonly appearance = this;
    public workspaceId = "";
    public content = $state.raw<SettingsPageContentAnswer | null>(null);
    public readonly menus = new MenuLayer();
    public readonly controls: DesktopSettingsControls = new DesktopSettingsControls(this);
    public readonly commits = new SettingsCommits(this);

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader, top, id) => {
            this.nextID = id;
            const destination = readSettingsDestination(reader);
            if (destination === SettingsDestination.adBlocking) {
                this.blocking ??= new AdBlockingPage(this);
                this.blocking.read(reader, id);
            }
            if (destination === SettingsDestination.shortcuts) {
                this.shortcuts ??= new ShortcutsPage(this, top);
                this.shortcuts.read(reader);
            }
            const shownPicture = this.picture?.revision ?? 0;
            this.downloads = undefined;
            this.privacy = undefined;
            for (const reading of readSettingsPageReadings(reader).readings) performSettingsReading(reading, this);
            const revealPicture = (this.picture?.revision ?? 0) > shownPicture;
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

    // #region Actions - Readings

    public defaultBrowserSettingsReading(reading: DefaultBrowserSettingsReading): void {
        this.status = reading.status;
    }

    public pictureInPictureSettingsReading(reading: PictureInPictureSettingsReading): void {
        this.picture = reading;
    }

    public appIdentitySettingsReading(reading: AppIdentitySettingsReading): void {
        this.about = reading;
    }

    public appearanceAccentSettingsReading(reading: AppearanceAccentSettingsReading): void {
        this.spaceAccent = reading.space;
        this.customAccent = reading.custom;
    }

    public tabTidyingSettingsReading(reading: TabTidyingSettingsReading): void {
        this.tidy = reading;
    }

    public searchSettingsReading(reading: SearchSettingsReading): void {
        this.workspaceId = reading.workspaceId;
        this.palette = reading.palette;
        this.catalog = reading.catalog;
    }

    public spaceDownloadsSettingsReading(reading: SpaceDownloadsSettingsReading): void {
        this.downloads = reading;
    }

    public spacePrivacySettingsReading(reading: SpacePrivacySettingsReading): void {
        this.privacy = reading;
    }

    // #endregion

    // #region Actions - Content

    public searchCatalog(): SearchCatalogChanged | null {
        return this.catalog;
    }

    public remember(): void {
        void this.post(this.messages.position, window.scrollY);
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
