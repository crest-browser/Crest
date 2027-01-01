import { tick } from "svelte";

import {
    type AboutPageSnapshot,
    type BrandColor,
    type GeneralPageSnapshot,
    type PalettePreferences,
    readAboutPageSnapshot,
    readAccentPageSnapshot,
    readGeneralPageSnapshot,
    readSearchPageSnapshot,
    readSearchProvider,
    readSettingsDestination,
    readSettingsPageContentAnswer,
    readSettingsSpaceTab,
    readSpaceBrowsingSnapshot,
    readSpacePrivacySnapshot,
    readTidyPageSnapshot,
    type SearchCatalogChanged,
    type SearchProvider,
    type SearchProviderPreview,
    SettingsDestination,
    type SettingsPageContentAnswer,
    SettingsSpaceTab,
    type SettingsSurface,
    type SpaceBrowsingSnapshot,
    type SpacePrivacySnapshot,
    type TidyPageSnapshot,
    type WireReader,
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

export class DesktopSettingsPage extends DefaultBrowserConnection implements SettingsPageModel {
    // #region Variables

    public about?: AboutPageSnapshot;
    public blocking?: AdBlockingPage;
    public browsing = $state.raw<SpaceBrowsingSnapshot>();
    public privacy = $state.raw<SpacePrivacySnapshot>();
    public shortcuts?: ShortcutsPage;
    public picture = $state.raw<GeneralPageSnapshot>();
    private catalog = $state.raw<SearchCatalogChanged | null>(null);
    public palette = $state.raw<PalettePreferences>();
    public nextID = "";
    public spaceAccent = $state.raw<BrandColor>();
    public tidy = $state.raw<TidyPageSnapshot>();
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
            if (destination === SettingsDestination.about) this.about = readAboutPageSnapshot(reader);
            if (destination === SettingsDestination.adBlocking) {
                this.blocking ??= new AdBlockingPage(this);
                this.blocking.read(reader, id);
            }
            if (destination === SettingsDestination.spaces) this.readSpace(reader);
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

    private readSpace(reader: WireReader): void {
        const tab = readSettingsSpaceTab(reader);
        if (tab === SettingsSpaceTab.browsing) {
            this.privacy = undefined;
            this.browsing = readSpaceBrowsingSnapshot(reader);
            return;
        }
        if (tab !== SettingsSpaceTab.privacy) throw new Error("Unavailable Space settings tab.");
        this.browsing = undefined;
        this.privacy = readSpacePrivacySnapshot(reader);
    }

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
