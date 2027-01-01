import {
    type Intent,
    type PalettePreferences,
    readPalettePreferences,
    readSearchCatalogChanged,
    readSearchProvider,
    readSettingsPageContentAnswer,
    ResetSearchProviders,
    type SearchCatalogChanged,
    type SearchProvider,
    type SearchProviderPreview,
    type SettingsCommit,
    type SettingsPageContentAnswer,
    SettingsSurface,
    WireWriter,
    writeSearchProviderPreview,
} from "@crest/contracts";

import PaletteSectionsSurface from "../settings/PaletteSectionsSurface.svelte";
import { SearchProviderList } from "../settings/SearchProviderList.svelte";
import SearchProvidersSurface from "../settings/SearchProvidersSurface.svelte";
import { SettingsCommits } from "../settings/SettingsCommits";
import { SettingsControlView } from "../settings/SettingsControlView";
import { SettingsControlViews } from "../settings/SettingsControlViews";
import type { SettingsPageModel } from "../settings/SettingsPageModel";
import { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import { PageConnection } from "./PageConnection";

export class SearchPage extends PageConnection implements SettingsPageModel {
    // #region Variables

    private readonly providers = new SearchProviderList(this);
    private catalog = $state.raw<SearchCatalogChanged | null>(null);
    private palette = $state.raw<PalettePreferences>();
    private nextProvider = "";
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
            this.nextProvider = id;
            this.workspaceId = reader.readGuid();
            this.palette = readPalettePreferences(reader);
            this.catalog = readSearchCatalogChanged(reader);
            const first = !this.content;
            this.content = readSettingsPageContentAnswer(reader);
            if (first) requestAnimationFrame(() => this.scroll?.scrollTo(0, top));
        });
    }

    // #endregion

    // #region Actions - Content

    public providerID(): string {
        return this.nextProvider;
    }

    public searchCatalog(): SearchCatalogChanged | null {
        return this.catalog;
    }

    public remember(): void {
        if (this.scroll) this.messages.position.postMessage(this.scroll.scrollTop);
    }

    public of(surface: SettingsSurface): SettingsControlView {
        if (surface === SettingsSurface.searchProviders) {
            return SettingsControlView.unframed(SearchProvidersSurface, { providers: this.providers });
        }
        if (surface === SettingsSurface.paletteSections) {
            return SettingsControlView.row(PaletteSectionsSurface, { session: this, preferences: () => this.palette });
        }
        throw new Error("Unexpected surface in Search.");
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
        const reply = await this.messages.preview.postMessage(this.encode(writer));
        const reader = this.reader(reply);
        const preview = readSearchProvider(reader);
        reader.ensureEnd();
        return preview;
    }

    // #endregion
}
