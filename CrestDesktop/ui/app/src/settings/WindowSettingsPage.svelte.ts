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
import type { SettingsNavigation } from "./SettingsNavigation.svelte";
import type { SettingsPageModel } from "./SettingsPageModel";
import { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";
import { WindowSettingsCommits } from "./WindowSettingsCommits.svelte";
import { WindowSettingsControls } from "./WindowSettingsControls";

// #region Types

export type SettingsPageQuestion = SettingsPageContent | SettingsSpaceTabContent;

// #endregion

/** Adopts the prepared answer and subscribes to its changes for this page’s lifetime. */
export class WindowSettingsPage implements SettingsPageModel {
    // #region Static Variables

    private static readonly systemFeatures: readonly OperatingSystemFeature[] = [];

    // #endregion

    // #region Variables

    private readonly answer: CoreAnswer<SettingsPageQuestion>;
    private readonly navigation: SettingsNavigation;

    public readonly commits: WindowSettingsCommits;
    public readonly menus: MenuLayer;
    public readonly controls: WindowSettingsControls;

    public get content(): SettingsPageContentAnswer | null {
        return this.commits.isCurrent ? this.answer.current : null;
    }

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        question: SettingsPageQuestion,
        menus: CoreMenuPresenter,
        navigation: SettingsNavigation,
        spaceOf: () => SpaceState,
    ) {
        this.navigation = navigation;
        this.commits =
            "tab" in question
                ? new SpaceSettingsCommits(session, question, spaceOf)
                : WindowSettingsCommits.forPage(session, question);
        $effect(() => () => this.commits.retire());
        this.menus = menus.layer;
        this.controls = new WindowSettingsControls(this, session, menus, spaceOf);
        const prepared = navigation.takePage(question);
        this.answer = new CoreAnswer(
            session,
            () => (this.commits.isCurrent && session.links() !== null ? question : null),
            prepared,
        );
    }

    // #endregion

    // #region Actions - Pages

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

    public static destinationQuestion(session: Session, destination: SettingsDestination): SettingsPageContent {
        const { workspaceId, windowId } = session;
        const systemFeatures = WindowSettingsPage.systemFeatures;
        return SettingsPageContent({ destination, workspaceId, windowId, systemFeatures, coversWindow: false });
    }

    public static spaceTabQuestion(session: Session, tab: SettingsSpaceTab, spaceId: string): SettingsSpaceTabContent {
        const systemFeatures = WindowSettingsPage.systemFeatures;
        return SettingsSpaceTabContent({ tab, workspaceId: session.workspaceId, spaceId, systemFeatures });
    }

    public open(destination: SettingsDestination): void {
        this.navigation.showPage(destination);
    }

    public openSpace(spaceId: string, tab: SettingsSpaceTab): void {
        this.navigation.showSpace(spaceId, tab);
    }

    // #endregion
}
