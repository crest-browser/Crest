import {
    Catalog,
    SettingsSurface,
    type SettingsSurfaceVisitor,
    type SpaceState,
    TextFormat,
    visitSettingsSurface,
} from "@crest/contracts";

import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { FilterListUpdater } from "../FilterListUpdater";
import type { Session } from "../Session";
import AppIcon from "../shell/AppIcon.svelte";
import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
import { ReleasePages } from "../updates/ReleasePages";
import { AppearanceAccent } from "./AppearanceAccent";
import AppearanceAccentSurface from "./AppearanceAccentSurface.svelte";
import AppIdentitySurface from "./AppIdentitySurface.svelte";
import ClearBrowsingDataSurface from "./ClearBrowsingDataSurface.svelte";
import DataPortabilitySurface from "./DataPortabilitySurface.svelte";
import { DefaultBrowserCheck } from "./DefaultBrowserCheck.svelte";
import { DefaultBrowserFootnote } from "./DefaultBrowserFootnote";
import DefaultBrowserSurface from "./DefaultBrowserSurface.svelte";
import DownloadLocationSurface from "./DownloadLocationSurface.svelte";
import EngineFeatureFlagsSurface from "./EngineFeatureFlagsSurface.svelte";
import ExtensionsTab from "./ExtensionsTab.svelte";
import { FilterListsModel } from "./FilterListsModel";
import LinkRoutesSurface from "./LinkRoutesSurface.svelte";
import { LookAndFeelPreview } from "./LookAndFeelPreview.svelte";
import LookAndFeelPreviewSurface from "./LookAndFeelPreviewSurface.svelte";
import PaletteSectionsSurface from "./PaletteSectionsSurface.svelte";
import ReleaseNotesSurface from "./ReleaseNotesSurface.svelte";
import { RestoreSearchProvidersQuestion } from "./RestoreSearchProvidersQuestion";
import { SavedSitePermissions } from "./SavedSitePermissions.svelte";
import SavedSitePermissionsSurface from "./SavedSitePermissionsSurface.svelte";
import { SearchProviderList } from "./SearchProviderList.svelte";
import SearchProvidersSurface from "./SearchProvidersSurface.svelte";
import type { SettingsCommits } from "./SettingsCommits";
import { SettingsControlView } from "./SettingsControlView";
import type { SettingsPageModel } from "./SettingsPageModel";
import ShortcutsSurface from "./Shortcuts/ShortcutsSurface.svelte";
import { SoftwareUpdatesFootnote } from "./SoftwareUpdatesFootnote";
import SoftwareUpdatesSurface from "./SoftwareUpdatesSurface.svelte";
import { SpaceDownloadFolder } from "./SpaceDownloadFolder";
import { SpaceIconDisplayCards } from "./SpaceIconDisplayCards";
import SpaceIconDisplaySurface from "./SpaceIconDisplaySurface.svelte";
import SpaceLockSurface from "./SpaceLockSurface.svelte";
import { SpaceLockSwitch } from "./SpaceLockSwitch.svelte";
import WebsiteDataSurface from "./WebsiteDataSurface.svelte";
import WindowLayoutSurface from "./WindowLayoutSurface.svelte";

/** Creates each custom control only when its page offers it. Edits survive fresh answers for the same page. */
export class SettingsSurfaceViews implements SettingsSurfaceVisitor<SettingsControlView> {
    // #region Variables

    private readonly page: SettingsPageModel;
    private readonly session: Session;
    private readonly menus: CoreMenuPresenter;
    private readonly commits: SettingsCommits;
    private readonly spaceOf: () => SpaceState;
    private defaultBrowserCheck?: DefaultBrowserCheck;
    private filterLists?: FilterListsModel;
    private spaceIconCards?: SpaceIconDisplayCards;
    private accent?: AppearanceAccent;
    private lock?: SpaceLockSwitch;
    private permissions?: SavedSitePermissions;
    private downloadFolder?: SpaceDownloadFolder;
    private searchProviderList?: SearchProviderList;
    private lookAndFeel?: LookAndFeelPreview;
    private releasePages?: ReleasePages;

    private get filters(): FilterListsModel {
        return (this.filterLists ??= new FilterListsModel({
            core: this.session.core,
            filterLists: this.session.filterLists,
            listID: () => crypto.randomUUID(),
            checkList: (question) => this.session.core.query(question),
            sites: (question) => new CoreAnswer(this.session, question),
            checkUpdates: () => FilterListUpdater.current?.check(),
        }));
    }

    // #endregion

    // #region Constructors

    /** The surfaces of `page`, whose rows drawn by hand keep its frame and commit through it. */
    public constructor(
        page: SettingsPageModel,
        session: Session,
        menus: CoreMenuPresenter,
        commits: SettingsCommits,
        spaceOf: () => SpaceState,
    ) {
        this.page = page;
        this.session = session;
        this.menus = menus;
        this.commits = commits;
        this.spaceOf = spaceOf;
    }

    // #endregion

    // #region Actions - Surfaces

    /** The component that draws `surface`'s row, with its props. */
    public of(surface: SettingsSurface): SettingsControlView {
        return visitSettingsSurface(surface, this);
    }

    public defaultBrowser(): SettingsControlView {
        const check = (this.defaultBrowserCheck ??= DefaultBrowserCheck.of(this.session));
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

    public linkRoutes(): SettingsControlView {
        return SettingsControlView.row(LinkRoutesSurface, {
            page: this.page,
            sender: this.session.core,
            routeID: () => crypto.randomUUID(),
        });
    }

    public appIdentity(): SettingsControlView {
        return SettingsControlView.row(AppIdentitySurface, {
            version: TextFormat.shared.format(Catalog.text("Version %@"), [this.session.buildVersion]),
            Icon: AppIcon,
        });
    }

    public softwareUpdates(): SettingsControlView {
        return SettingsControlView.row(
            SoftwareUpdatesSurface,
            { releasePages: (this.releasePages ??= new ReleasePages(this.session)) },
            new SoftwareUpdatesFootnote(),
        );
    }

    public releaseNotes(): SettingsControlView {
        const releases = (this.releasePages ??= new ReleasePages(this.session));
        return SettingsControlView.row(ReleaseNotesSurface, {
            version: this.session.buildVersion,
            openCurrent: () => void releases.openCurrent(),
        });
    }

    public dataPortability(): SettingsControlView {
        return SettingsControlView.row(DataPortabilitySurface, { session: this.session });
    }

    public paletteSections(): SettingsControlView {
        return SettingsControlView.row(PaletteSectionsSurface, {
            session: this.session,
            preferences: () => this.session.state.workspaces.get(this.session.workspaceId)?.appPreferences?.palette,
        });
    }

    public searchProviders(): SettingsControlView {
        return SettingsControlView.unframed(SearchProvidersSurface, {
            providers: (this.searchProviderList ??= new SearchProviderList({
                providerID: () => crypto.randomUUID(),
                core: this.session.core,
                searchCatalog: this.session.searchCatalog,
                askToRestore: (providers) =>
                    WindowQuestions.of(this.session)?.ask(new RestoreSearchProvidersQuestion(providers)),
            })),
        });
    }

    public adsAndTrackersFilterLists(): SettingsControlView {
        return this.filters.view(SettingsSurface.adsAndTrackersFilterLists);
    }

    public regionalFilterLists(): SettingsControlView {
        return this.filters.view(SettingsSurface.regionalFilterLists);
    }

    public annoyancesFilterLists(): SettingsControlView {
        return this.filters.view(SettingsSurface.annoyancesFilterLists);
    }

    public filterListUpdates(): SettingsControlView {
        return this.filters.view(SettingsSurface.filterListUpdates);
    }

    public customFilterLists(): SettingsControlView {
        return this.filters.view(SettingsSurface.customFilterLists);
    }

    public customFilters(): SettingsControlView {
        return this.filters.view(SettingsSurface.customFilters);
    }

    public blockingSites(): SettingsControlView {
        return this.filters.view(SettingsSurface.blockingSites);
    }

    public shortcuts(): SettingsControlView {
        return SettingsControlView.unframed(ShortcutsSurface, {
            session: this.session,
            menus: this.menus,
            commits: this.commits,
        });
    }

    public engineFeatureFlags(): SettingsControlView {
        return SettingsControlView.unframed(EngineFeatureFlagsSurface, {
            session: this.session,
            spaceOf: this.spaceOf,
        });
    }

    public lookAndFeelPreview(): SettingsControlView {
        return SettingsControlView.unframed(LookAndFeelPreviewSurface, {
            preview: (this.lookAndFeel ??= new LookAndFeelPreview(this.session, this.spaceOf)),
        });
    }

    public addressBarPlacement(): SettingsControlView {
        return this.neverOffered(SettingsSurface.addressBarPlacement);
    }

    public spaceIconDisplay(): SettingsControlView {
        return SettingsControlView.row(SpaceIconDisplaySurface, {
            cards: (this.spaceIconCards ??= new SpaceIconDisplayCards(this.session)),
        });
    }

    public windowLayout(): SettingsControlView {
        return SettingsControlView.row(WindowLayoutSurface, {
            session: this.session,
            preview: (this.lookAndFeel ??= new LookAndFeelPreview(this.session, this.spaceOf)),
        });
    }

    public appearanceAccent(): SettingsControlView {
        return SettingsControlView.row(AppearanceAccentSurface, {
            page: this.page,
            accent: (this.accent ??= new AppearanceAccent(this.session, () => this.spaceOf().settings.paint.primary)),
        });
    }

    public appIcon(): SettingsControlView {
        return this.neverOffered(SettingsSurface.appIcon);
    }

    public downloadLocation(): SettingsControlView {
        return SettingsControlView.row(DownloadLocationSurface, {
            location: (this.downloadFolder ??= new SpaceDownloadFolder(this.session, this.spaceOf)),
        });
    }

    public spaceLock(): SettingsControlView {
        return SettingsControlView.row(SpaceLockSurface, {
            lock: (this.lock ??= new SpaceLockSwitch(this.session, this.menus, this.spaceOf)),
        });
    }

    public systemPermissions(): SettingsControlView {
        return this.neverOffered(SettingsSurface.systemPermissions);
    }

    public chosenSpacePrivacy(): SettingsControlView {
        return this.neverOffered(SettingsSurface.chosenSpacePrivacy);
    }

    /** The live registry for the Space whose Extensions tab was prepared. */
    public spaceExtensions(): SettingsControlView {
        return SettingsControlView.unframed(ExtensionsTab, { session: this.session, space: this.spaceOf() });
    }

    public savedSitePermissions(): SettingsControlView {
        return SettingsControlView.row(SavedSitePermissionsSurface, {
            permissions: (this.permissions ??= new SavedSitePermissions(this.session, this.menus, this.spaceOf)),
        });
    }

    public websiteData(): SettingsControlView {
        return SettingsControlView.row(WebsiteDataSurface, {
            session: this.session,
            menus: this.menus,
            spaceOf: this.spaceOf,
        });
    }

    public clearBrowsingData(): SettingsControlView {
        return SettingsControlView.row(ClearBrowsingDataSurface, {
            session: this.session,
            layer: this.menus.layer,
            spaceOf: this.spaceOf,
        });
    }

    /** A surface the core never offers Windows, which arriving means a rule changed underneath the page. */
    private neverOffered(surface: SettingsSurface): never {
        throw new Error(
            `The core never offers the ${surface.name} Settings row on Windows, yet a page asked to draw it.`,
        );
    }

    // #endregion
}
