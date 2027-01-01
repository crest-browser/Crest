import {
    type OperatingSystemFeature,
    type SettingsDestination,
    SettingsPageContent,
    type SettingsPageContentAnswer,
    SettingsSpaceTab,
    SettingsSpaceTabContent,
    type SpaceState,
} from "@crest/contracts";

import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { PreparedAnswer } from "../core/PreparedAnswer";
import type { Session } from "../Session";
import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import type { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import { ExtensionRegistry } from "./ExtensionRegistry";
import type { SettingsCommits } from "./SettingsCommits";
import { SettingsControlViews } from "./SettingsControlViews";
import type { SettingsNavigation } from "./SettingsNavigation.svelte";
import type { SettingsPageModel } from "./SettingsPageModel";
import { SettingsSurfaceViews } from "./SettingsSurfaceViews";
import { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";
import { WindowSettingsCommits } from "./WindowSettingsCommits";

// #region Types

/** What the core is asked for a page: a destination's (`SettingsPageContent`) or a tab of a Space's page (`SettingsSpaceTabContent`). */
export type SettingsPageQuestion = SettingsPageContent | SettingsSpaceTabContent;

// #endregion

/**
 * One Settings page the core describes, as its `SettingsPageContent` answers
 * it for this window's workspace, or a tab of a Space's page as its
 * `SettingsSpaceTabContent` answers it for that Space: its groups and rows as
 * this device offers them now, which it asks again whenever the core
 * publishes a change the query declares, and what changing a row commits.
 * Settings asks the core for the page before it shows it (`prepare`), so the
 * page is whole from its first frame. It never decides which row shows or
 * what it says; the core does.
 */
export class WindowSettingsPage implements SettingsPageModel {
    // #region Static Variables

    /** The features an operating system offers only from a version of its own that Windows has: none of them. */
    private static readonly systemFeatures: readonly OperatingSystemFeature[] = [];

    // #endregion

    // #region Variables

    private readonly available: boolean;
    private readonly answer: CoreAnswer<SettingsPageQuestion>;
    private readonly navigation: SettingsNavigation;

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
        return this.available ? this.answer.current : null;
    }

    // #endregion

    // #region Constructors

    /**
     * Takes the prepared answer for this page once. Each new Space assignment
     * owns its own edits and releases them when its form goes away.
     */
    public constructor(
        session: Session,
        question: SettingsPageQuestion,
        menus: CoreMenuPresenter,
        navigation: SettingsNavigation,
        spaceOf: () => SpaceState,
    ) {
        this.navigation = navigation;
        const space = "tab" in question ? new SpaceSettingsCommits(session, question, spaceOf) : null;
        this.commits = space ?? new WindowSettingsCommits(session);
        this.available = $derived(!space || space.isCurrent);
        if (space) $effect(() => () => space.retire());
        this.menus = menus.layer;
        this.surfaces = new SettingsSurfaceViews(this, session, menus, spaceOf);
        this.controls = new SettingsControlViews(this);
        const prepared = navigation.takePage(question);
        this.answer = new CoreAnswer(
            session,
            () => (this.available && session.links() !== null ? question : null),
            prepared,
        );
    }

    // #endregion

    // #region Actions - Pages

    /** Asks the core what `question` asks, as Settings does before it shows the page; the link preferences are adopted. */
    public static async prepare(
        session: Session,
        question: SettingsPageQuestion,
    ): Promise<PreparedAnswer<SettingsPageQuestion>> {
        const answer = PreparedAnswer.ask(session.core, question);
        if ("tab" in question && question.tab === SettingsSpaceTab.extensions) {
            const space = session.core.state.space(session.workspaceId, question.spaceId);
            if (space) {
                const [prepared] = await Promise.all([answer, ExtensionRegistry.of(session).prepare(space)]);
                return prepared;
            }
        }
        return answer;
    }

    /** What the core is asked for `destination`'s page in this window's workspace. */
    public static destinationQuestion(session: Session, destination: SettingsDestination): SettingsPageContent {
        const { workspaceId, windowId } = session;
        const systemFeatures = WindowSettingsPage.systemFeatures;
        return SettingsPageContent({ destination, workspaceId, windowId, systemFeatures });
    }

    /** What the core is asked for `tab` of the page of the Space `spaceId` in this window's workspace. */
    public static spaceTabQuestion(session: Session, tab: SettingsSpaceTab, spaceId: string): SettingsSpaceTabContent {
        const systemFeatures = WindowSettingsPage.systemFeatures;
        return SettingsSpaceTabContent({ tab, workspaceId: session.workspaceId, spaceId, systemFeatures });
    }

    /** Opens another page of Settings, as a navigation row leads to one. */
    public open(destination: SettingsDestination): void {
        this.navigation.showPage(destination);
    }

    /** Opens `tab` of the page of the Space `spaceId`, as a row of a Space leads to it. */
    public openSpace(spaceId: string, tab: SettingsSpaceTab): void {
        this.navigation.showSpace(spaceId, tab);
    }

    // #endregion
}
