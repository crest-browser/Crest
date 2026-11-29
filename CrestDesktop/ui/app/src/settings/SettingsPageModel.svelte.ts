import {
    type OperatingSystemFeature,
    type SettingsCommit,
    SettingsDestination,
    SettingsPageContent,
    type SettingsPageContentAnswer,
    type SpaceState,
} from "@crest/contracts";

import type { Session } from "../boot";
import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { PreparedAnswer } from "../core/PreparedAnswer";
import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import type { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import { LinkPreferencesAdoption } from "./LinkPreferencesAdoption.svelte";
import { SettingsCommits } from "./SettingsCommits";
import { SettingsControlViews } from "./SettingsControlViews";
import type { SettingsPageNavigator } from "./SettingsNavigation.svelte";
import { SettingsSurfaceViews } from "./SettingsSurfaceViews";

/**
 * One Settings page the core describes, as its `SettingsPageContent` answers
 * it for this window's workspace: its groups and rows as this device offers
 * them now, which it asks again whenever the core publishes a change the
 * query declares, and what changing a row commits. Settings asks the core
 * for the page before it shows it (`prepare`), so the page is whole from its
 * first frame. It never decides which row shows or what it says; the core
 * does.
 */
export class SettingsPageModel {
    // #region Static Variables

    /** The pages the core describes; every other page of Settings is still drawn by hand. */
    private static readonly described: readonly SettingsDestination[] = [
        SettingsDestination.general,
        SettingsDestination.tabs,
        SettingsDestination.links,
        SettingsDestination.search,
        SettingsDestination.shortcuts,
        SettingsDestination.adBlocking,
        SettingsDestination.advanced,
        SettingsDestination.featureFlags,
        SettingsDestination.about,
        SettingsDestination.lookAndFeel,
        SettingsDestination.moreCustomization,
    ];

    /** The features an operating system offers only from a version of its own that Windows has: none of them. */
    private static readonly systemFeatures: readonly OperatingSystemFeature[] = [];

    // #endregion

    // #region Variables

    private readonly answer: CoreAnswer<SettingsPageContent>;
    private readonly links: LinkPreferencesAdoption;
    private readonly navigation: SettingsPageNavigator;

    /** What changing a row commits, and the question a confirmed commit asks. */
    public readonly commits: SettingsCommits;

    /** The window's menus, which a row's menu of options opens on. */
    public readonly menus: MenuLayer;

    /** The component each row's control is drawn with. */
    public readonly controls: SettingsControlViews;

    /** The component each row the platform draws by hand is drawn with. */
    public readonly surfaces: SettingsSurfaceViews;

    /** The page as the core answered it last, or null before its first answer. */
    public get content(): SettingsPageContentAnswer | null {
        return this.answer.current;
    }

    // #endregion

    // #region Constructors

    /**
     * `destination`'s page, starting from `prepared`, the answer Settings
     * asked for before showing it, whose menus open on the window's `menus`.
     */
    public constructor(
        session: Session,
        destination: SettingsDestination,
        menus: CoreMenuPresenter,
        navigation: SettingsPageNavigator,
        spaceOf: () => SpaceState,
        prepared: PreparedAnswer<SettingsPageContent> | null,
    ) {
        this.links = new LinkPreferencesAdoption(session);
        this.navigation = navigation;
        this.commits = new SettingsCommits(session);
        this.menus = menus.layer;
        this.surfaces = new SettingsSurfaceViews(this, session, menus, this.commits, spaceOf);
        this.controls = new SettingsControlViews(this);
        this.answer = new CoreAnswer(
            session,
            () => (this.links.isAdopted ? SettingsPageModel.question(session, destination) : null),
            prepared,
        );
    }

    // #endregion

    // #region Actions - Pages

    /** Whether the core describes `destination`'s page, which this object then holds. */
    public static describes(destination: SettingsDestination): boolean {
        return SettingsPageModel.described.includes(destination);
    }

    /** Asks the core for `destination`'s page, as Settings does before it shows it; the link preferences are adopted. */
    public static prepare(
        session: Session,
        destination: SettingsDestination,
    ): Promise<PreparedAnswer<SettingsPageContent>> {
        return PreparedAnswer.ask(session.core, SettingsPageModel.question(session, destination));
    }

    private static question(session: Session, destination: SettingsDestination): SettingsPageContent {
        const systemFeatures = SettingsPageModel.systemFeatures;
        return SettingsPageContent({ destination, workspaceId: session.workspaceId, systemFeatures });
    }

    /** Does what changing a row commits. */
    public commit(change: SettingsCommit): void {
        this.commits.commit(change);
    }

    /** Opens another page of Settings, as a navigation row leads to one. */
    public open(destination: SettingsDestination): void {
        this.navigation.showPage(destination);
    }

    // #endregion
}
