import { type BrandColor, Catalog, type PalettePreferences, type SpaceState, TextFormat } from "@crest/contracts";

import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { FilterListUpdater } from "../FilterListUpdater";
import type { Session } from "../Session";
import AppIcon from "../shell/AppIcon.svelte";
import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import { ReleasePages } from "../updates/ReleasePages";
import { SoftwareUpdates } from "../updates/SoftwareUpdates.svelte";
import type { AppearanceCard, AppearanceCards } from "./AppearanceCards.svelte";
import AppearanceCardsSurface from "./AppearanceCardsSurface.svelte";
import AppIdentitySurface from "./AppIdentitySurface.svelte";
import ClearBrowsingDataSurface from "./ClearBrowsingDataSurface.svelte";
import DataPortabilitySurface from "./DataPortabilitySurface.svelte";
import { DefaultBrowserCheck } from "./DefaultBrowserCheck.svelte";
import DownloadLocationSurface from "./DownloadLocationSurface.svelte";
import EngineFeatureFlagsSurface from "./EngineFeatureFlagsSurface.svelte";
import ExtensionsTab from "./ExtensionsTab.svelte";
import { FilterListsModel } from "./FilterListsModel";
import { LookAndFeelPreview } from "./LookAndFeelPreview.svelte";
import LookAndFeelPreviewSurface from "./LookAndFeelPreviewSurface.svelte";
import ReleaseNotesSurface from "./ReleaseNotesSurface.svelte";
import { SavedSitePermissions } from "./SavedSitePermissions.svelte";
import SavedSitePermissionsSurface from "./SavedSitePermissionsSurface.svelte";
import { type PlacedSettingsRow, SettingsControlView } from "./SettingsControlView";
import { SettingsControlViews } from "./SettingsControlViews";
import type { SettingsPageModel } from "./SettingsPageModel";
import ShortcutsSurface from "./Shortcuts/ShortcutsSurface.svelte";
import SoftwareUpdatesSurface from "./SoftwareUpdatesSurface.svelte";
import { SpaceDownloadFolder } from "./SpaceDownloadFolder";
import { SpaceIconDisplayCards } from "./SpaceIconDisplayCards";
import SpaceLockSurface from "./SpaceLockSurface.svelte";
import { SpaceLockSwitch } from "./SpaceLockSwitch.svelte";
import { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";
import WebsiteDataSurface from "./WebsiteDataSurface.svelte";
import { WindowLayoutCards } from "./WindowLayoutCards.svelte";

/** Creates each custom control only when its page offers it. Edits survive fresh answers for the same page. */
export class WindowSettingsControls extends SettingsControlViews {
    // #region Variables

    private readonly session: Session;
    private readonly menus: CoreMenuPresenter;
    private readonly spaceOf: () => SpaceState;
    private defaultBrowserCheck?: DefaultBrowserCheck;
    private filterLists?: FilterListsModel;
    private lock?: SpaceLockSwitch;
    private permissions?: SavedSitePermissions;
    private downloadFolder?: SpaceDownloadFolder;
    private lookAndFeel?: LookAndFeelPreview;
    private releasePages?: ReleasePages;

    private get preview(): LookAndFeelPreview {
        return (this.lookAndFeel ??= new LookAndFeelPreview(this.session, this.spaceOf));
    }

    protected get check(): DefaultBrowserCheck {
        return (this.defaultBrowserCheck ??= DefaultBrowserCheck.of(this.session));
    }

    private get space(): SpaceSettingsCommits {
        const commits = this.page.commits;
        if (!(commits instanceof SpaceSettingsCommits)) throw new Error("A Space control needs its Space tab.");
        return commits;
    }

    protected get filters(): FilterListsModel {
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
    public constructor(page: SettingsPageModel, session: Session, menus: CoreMenuPresenter, spaceOf: () => SpaceState) {
        super(page, session);
        this.session = session;
        this.menus = menus;
        this.spaceOf = spaceOf;
    }

    // #endregion

    // #region Actions - Surfaces

    protected identifier(): string {
        return crypto.randomUUID();
    }

    protected preferences(): PalettePreferences | undefined {
        return this.session.state.workspaces.get(this.session.workspaceId)?.appPreferences?.palette;
    }

    protected spaceAccent(): BrandColor {
        return this.spaceOf().settings.paint.primary;
    }

    public appIdentity(): SettingsControlView {
        return SettingsControlView.row(AppIdentitySurface, {
            version: TextFormat.shared.format(Catalog.text("Version %@"), [this.session.buildVersion]),
            Icon: AppIcon,
        });
    }

    public override softwareUpdates(): SettingsControlView {
        return SettingsControlView.row(
            SoftwareUpdatesSurface,
            { releasePages: (this.releasePages ??= new ReleasePages(this.session)) },
            () => SoftwareUpdates.shared.guidance,
        );
    }

    public releaseNotes(): SettingsControlView {
        const releases = (this.releasePages ??= new ReleasePages(this.session));
        return SettingsControlView.row(ReleaseNotesSurface, {
            version: this.session.buildVersion,
            openCurrent: () => void releases.openCurrent(),
        });
    }

    public override dataPortability(): SettingsControlView {
        return SettingsControlView.row(DataPortabilitySurface, { session: this.session });
    }

    public shortcuts(): SettingsControlView {
        return SettingsControlView.unframed(ShortcutsSurface, {
            session: this.session,
            menus: this.menus,
            commits: this.page.commits,
        });
    }

    public override engineFeatureFlags(): SettingsControlView {
        return SettingsControlView.unframed(EngineFeatureFlagsSurface, {
            session: this.session,
            spaceOf: this.spaceOf,
        });
    }

    public override lookAndFeelPreview(): SettingsControlView {
        return SettingsControlView.unframed(LookAndFeelPreviewSurface, {
            preview: this.preview,
        });
    }

    private cards<Card extends AppearanceCard>(create: () => AppearanceCards<Card>): SettingsControlView {
        return SettingsControlView.row<PlacedSettingsRow & { create: typeof create }>(AppearanceCardsSurface, {
            create,
        });
    }

    public override spaceIconDisplay(): SettingsControlView {
        return this.cards(() => new SpaceIconDisplayCards(this.session));
    }

    public override windowLayout(): SettingsControlView {
        return this.cards(() => new WindowLayoutCards(this.session, this.preview));
    }

    public downloadLocation(): SettingsControlView {
        return SettingsControlView.row(DownloadLocationSurface, {
            location: (this.downloadFolder ??= SpaceDownloadFolder.inWindow(this.space)),
        });
    }

    public spaceLock(): SettingsControlView {
        return SettingsControlView.row(SpaceLockSurface, {
            lock: (this.lock ??= new SpaceLockSwitch(this.space, this.menus)),
        });
    }

    /** The live registry for the Space whose Extensions tab was prepared. */
    public override spaceExtensions(): SettingsControlView {
        return SettingsControlView.unframed(ExtensionsTab, { owner: this.space, space: this.spaceOf() });
    }

    public savedSitePermissions(): SettingsControlView {
        return SettingsControlView.row(SavedSitePermissionsSurface, {
            permissions: (this.permissions ??= SavedSitePermissions.inWindow(this.space, this.menus)),
        });
    }

    public websiteData(): SettingsControlView {
        return SettingsControlView.row(WebsiteDataSurface, {
            space: this.space,
            menus: this.menus,
        });
    }

    public clearBrowsingData(): SettingsControlView {
        return SettingsControlView.row(ClearBrowsingDataSurface, {
            space: this.space,
            layer: this.menus.layer,
        });
    }

    // #endregion
}
