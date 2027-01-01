import {
    type BrandColor,
    type Intent,
    type PalettePreferences,
    readBrandColor,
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
    SettingsSection,
    SettingsSurface,
    WireWriter,
    writeSearchProviderPreview,
} from "@crest/contracts";

import { AppearanceAccent } from "../settings/AppearanceAccent";
import AppearanceAccentSurface from "../settings/AppearanceAccentSurface.svelte";
import LinkRoutesSurface from "../settings/LinkRoutesSurface.svelte";
import PaletteSectionsSurface from "../settings/PaletteSectionsSurface.svelte";
import { SearchProviderList } from "../settings/SearchProviderList.svelte";
import SearchProvidersSurface from "../settings/SearchProvidersSurface.svelte";
import { SettingsCommits } from "../settings/SettingsCommits";
import { SettingsControlView } from "../settings/SettingsControlView";
import { SettingsControlViews } from "../settings/SettingsControlViews";
import type { SettingsPageModel } from "../settings/SettingsPageModel";
import { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import { PageConnection } from "./PageConnection";
import SystemSettingsRow from "./SystemSettingsRow.svelte";

export class DesktopSettingsPage extends PageConnection implements SettingsPageModel {
    // #region Variables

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
    public scroll = $state.raw<HTMLDivElement>();

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader, top, id) => {
            this.nextID = id;
            const destination = readSettingsDestination(reader);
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
            const content = readSettingsPageContentAnswer(reader);
            this.content =
                destination === SettingsDestination.lookAndFeel
                    ? {
                          ...content,
                          sections: content.sections.filter(
                              (section) => section.section !== SettingsSection.lookAndFeelPreview,
                          ),
                      }
                    : content;
            if (first) requestAnimationFrame(() => this.scroll?.scrollTo(0, top));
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
        if (this.scroll) void this.post(this.messages.position, this.scroll.scrollTop);
    }

    public of(surface: SettingsSurface): SettingsControlView {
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
        if (surface === SettingsSurface.appIcon) {
            return SettingsControlView.row(SystemSettingsRow, { activate: () => void this.post(this.messages.icon) });
        }
        if (surface === SettingsSurface.tabTidying && this.tidy) {
            return SettingsControlView.row(
                SystemSettingsRow,
                { toggle: this.tidy, activate: () => void this.post(this.messages.tidy) },
                this.tidy,
            );
        }
        if (surface === SettingsSurface.linkRoutes) {
            return SettingsControlView.row(LinkRoutesSurface, { page: this, sender: this, routeID: () => this.nextID });
        }
        throw new Error("Unavailable settings control.");
    }

    public open(destination: SettingsDestination): void {
        if (destination === SettingsDestination.moreCustomization) void this.post(this.messages.more);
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
