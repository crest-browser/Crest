import {
    type BrandColor,
    type PalettePreferences,
    type SettingsActionControl,
    type SettingsControl,
    type SettingsControlVisitor,
    type SettingsDestinationControl,
    type SettingsLinkControl,
    type SettingsMenuControl,
    type SettingsNumberControl,
    type SettingsSegmentedControl,
    type SettingsSpaceLinksControl,
    SettingsSurface,
    type SettingsSurfaceControl,
    type SettingsSurfaceVisitor,
    type SettingsSwitchControl,
    visitSettingsControl,
    visitSettingsSurface,
} from "@crest/contracts";

import { AppearanceAccent } from "./AppearanceAccent";
import AppearanceAccentSurface from "./AppearanceAccentSurface.svelte";
import BlockingSitesSurface from "./BlockingSitesSurface.svelte";
import CustomFilterListsSurface from "./CustomFilterListsSurface.svelte";
import CustomFiltersSurface from "./CustomFiltersSurface.svelte";
import type { DefaultBrowserStatus } from "./DefaultBrowserCheck.svelte";
import DefaultBrowserRow from "./DefaultBrowserRow.svelte";
import DevelopmentSitesSurface from "./DevelopmentSitesSurface.svelte";
import FilterListGroupSurface from "./FilterListGroupSurface.svelte";
import type { FilterListsModel } from "./FilterListsModel";
import FilterListUpdatesSurface from "./FilterListUpdatesSurface.svelte";
import LinkRoutesSurface from "./LinkRoutesSurface.svelte";
import PaletteSectionsSurface from "./PaletteSectionsSurface.svelte";
import { SearchProviderList, type SearchSettingsSource } from "./SearchProviderList.svelte";
import SearchProvidersSurface from "./SearchProvidersSurface.svelte";
import SettingsActionRow from "./SettingsActionRow.svelte";
import { type PlacedSettingsRow, SettingsControlView } from "./SettingsControlView";
import SettingsDestinationRow from "./SettingsDestinationRow.svelte";
import SettingsLinkRow from "./SettingsLinkRow.svelte";
import SettingsMenuRow from "./SettingsMenuRow.svelte";
import SettingsNumberRow from "./SettingsNumberRow.svelte";
import type { SettingsPageModel } from "./SettingsPageModel";
import SettingsSegmentedRow from "./SettingsSegmentedRow.svelte";
import SettingsSpaceLinksRow from "./SettingsSpaceLinksRow.svelte";
import SettingsSwitchRow from "./SettingsSwitchRow.svelte";

// #region Types

interface SettingsSession extends Pick<SearchSettingsSource, "core" | "searchCatalog"> {
    readonly workspaceId: string;
    readonly appearance: { readonly customAccent: BrandColor | null };
}

// #endregion

/** Both hosts render the same generated controls. Editors survive refreshed answers for this page. */
export abstract class SettingsControlViews
    implements SettingsControlVisitor<SettingsControlView>, SettingsSurfaceVisitor<SettingsControlView>
{
    // #region Variables

    protected readonly page: SettingsPageModel;
    private readonly source: SettingsSession;
    private providers?: SearchProviderList;
    private accent?: AppearanceAccent;

    // #endregion

    // #region Constructors

    protected constructor(page: SettingsPageModel, source: SettingsSession) {
        this.page = page;
        this.source = source;
    }

    // #endregion

    // #region Abstract Methods

    protected abstract get filters(): FilterListsModel;
    protected abstract get check(): DefaultBrowserStatus;
    protected abstract identifier(): string;
    protected abstract preferences(): PalettePreferences | undefined;
    protected abstract spaceAccent(): BrandColor;

    public abstract appIdentity(): SettingsControlView;
    public abstract releaseNotes(): SettingsControlView;
    public abstract shortcuts(): SettingsControlView;
    public abstract downloadLocation(): SettingsControlView;
    public abstract spaceLock(): SettingsControlView;
    public abstract savedSitePermissions(): SettingsControlView;
    public abstract websiteData(): SettingsControlView;
    public abstract clearBrowsingData(): SettingsControlView;

    // #endregion

    // #region Actions - Rows

    /** The component that draws a row whose control is `control`, with its props. */
    public of(control: SettingsControl): SettingsControlView {
        return visitSettingsControl(control, this);
    }

    public settingsSwitchControl(control: SettingsSwitchControl): SettingsControlView {
        return SettingsControlView.row(SettingsSwitchRow, { control, page: this.page });
    }

    public settingsMenuControl(control: SettingsMenuControl): SettingsControlView {
        return SettingsControlView.row(SettingsMenuRow, { control, page: this.page });
    }

    public settingsNumberControl(control: SettingsNumberControl): SettingsControlView {
        return SettingsControlView.row(SettingsNumberRow, { control, page: this.page });
    }

    public settingsActionControl(control: SettingsActionControl): SettingsControlView {
        return SettingsControlView.row(SettingsActionRow, { control, page: this.page });
    }

    public settingsSurfaceControl(control: SettingsSurfaceControl): SettingsControlView {
        return visitSettingsSurface(control.surface, this);
    }

    public settingsDestinationControl(control: SettingsDestinationControl): SettingsControlView {
        return SettingsControlView.row(SettingsDestinationRow, { control, page: this.page });
    }

    public settingsLinkControl(control: SettingsLinkControl): SettingsControlView {
        return SettingsControlView.row(SettingsLinkRow, { control, page: this.page });
    }

    public settingsSegmentedControl(control: SettingsSegmentedControl): SettingsControlView {
        return SettingsControlView.row(SettingsSegmentedRow, { control, page: this.page });
    }

    public settingsSpaceLinksControl(control: SettingsSpaceLinksControl): SettingsControlView {
        return SettingsControlView.row(SettingsSpaceLinksRow, { control, page: this.page });
    }

    // #endregion

    // #region Actions - Shared surfaces

    public defaultBrowser(): SettingsControlView {
        const check = this.check;
        return SettingsControlView.row<PlacedSettingsRow & { check: DefaultBrowserStatus }>(
            DefaultBrowserRow,
            { check },
            () => check.detail,
        );
    }

    public linkRoutes(): SettingsControlView {
        return SettingsControlView.row(LinkRoutesSurface, {
            page: this.page,
            routeID: () => this.identifier(),
        });
    }

    public developmentSites(): SettingsControlView {
        return SettingsControlView.row(DevelopmentSitesSurface, { page: this.page });
    }

    public paletteSections(): SettingsControlView {
        return SettingsControlView.row(PaletteSectionsSurface, {
            session: this.source,
            preferences: () => this.preferences(),
        });
    }

    public searchProviders(): SettingsControlView {
        this.providers ??= new SearchProviderList({
            providerID: () => this.identifier(),
            core: this.source.core,
            searchCatalog: () => this.source.searchCatalog(),
            commits: this.page.commits,
        });
        return SettingsControlView.unframed(SearchProvidersSurface, { providers: this.providers });
    }

    public appearanceAccent(): SettingsControlView {
        this.accent ??= new AppearanceAccent(this.source, () => this.spaceAccent());
        return SettingsControlView.row(AppearanceAccentSurface, { page: this.page, accent: this.accent });
    }

    // #endregion

    // #region Actions - Ad blocking

    private group(surface: SettingsSurface): SettingsControlView {
        const group = surface.listGroup;
        if (!group) throw new Error("The filter list has no group.");
        return SettingsControlView.row(FilterListGroupSurface, { lists: this.filters, group });
    }

    public adsAndTrackersFilterLists(): SettingsControlView {
        return this.group(SettingsSurface.adsAndTrackersFilterLists);
    }

    public regionalFilterLists(): SettingsControlView {
        return this.group(SettingsSurface.regionalFilterLists);
    }

    public annoyancesFilterLists(): SettingsControlView {
        return this.group(SettingsSurface.annoyancesFilterLists);
    }

    public filterListUpdates(): SettingsControlView {
        return SettingsControlView.row(FilterListUpdatesSurface, { session: this.filters.session });
    }

    public customFilterLists(): SettingsControlView {
        return SettingsControlView.row(CustomFilterListsSurface, { session: this.filters.session });
    }

    public customFilters(): SettingsControlView {
        return SettingsControlView.row(CustomFiltersSurface, { session: this.filters.session });
    }

    public blockingSites(): SettingsControlView {
        return SettingsControlView.row(BlockingSitesSurface, { session: this.filters.session });
    }

    // #endregion

    // #region Actions - Platform surfaces

    protected unavailable(surface: SettingsSurface): never {
        throw new Error(`Unavailable Settings surface ${surface.name}.`);
    }

    public appIcon(): SettingsControlView {
        return this.unavailable(SettingsSurface.appIcon);
    }

    public translationLanguages(): SettingsControlView {
        return this.unavailable(SettingsSurface.translationLanguages);
    }

    public systemPermissions(): SettingsControlView {
        return this.unavailable(SettingsSurface.systemPermissions);
    }

    public pictureInPicturePreview(): SettingsControlView {
        return this.unavailable(SettingsSurface.pictureInPicturePreview);
    }

    public tabTidying(): SettingsControlView {
        return this.unavailable(SettingsSurface.tabTidying);
    }

    public softwareUpdates(): SettingsControlView {
        return this.unavailable(SettingsSurface.softwareUpdates);
    }

    public dataPortability(): SettingsControlView {
        return this.unavailable(SettingsSurface.dataPortability);
    }

    public engineFeatureFlags(): SettingsControlView {
        return this.unavailable(SettingsSurface.engineFeatureFlags);
    }

    public lookAndFeelPreview(): SettingsControlView {
        return this.unavailable(SettingsSurface.lookAndFeelPreview);
    }

    public spaceIconDisplay(): SettingsControlView {
        return this.unavailable(SettingsSurface.spaceIconDisplay);
    }

    public windowLayout(): SettingsControlView {
        return this.unavailable(SettingsSurface.windowLayout);
    }

    public touchLayout(): SettingsControlView {
        return this.unavailable(SettingsSurface.touchLayout);
    }

    public openTabsLook(): SettingsControlView {
        return this.unavailable(SettingsSurface.openTabsLook);
    }

    public spaceExtensions(): SettingsControlView {
        return this.unavailable(SettingsSurface.spaceExtensions);
    }

    public chosenSpacePrivacy(): SettingsControlView {
        return this.unavailable(SettingsSurface.chosenSpacePrivacy);
    }

    public addressBarPlacement(): SettingsControlView {
        return this.unavailable(SettingsSurface.addressBarPlacement);
    }

    // #endregion
}
