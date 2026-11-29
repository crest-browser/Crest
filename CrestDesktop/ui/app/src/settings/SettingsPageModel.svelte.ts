import {
    type OperatingSystemFeature,
    type SettingsCommit,
    SettingsDestination,
    SettingsPageContent,
    type SettingsPageContentAnswer,
} from "@crest/contracts";

import type { Session } from "../boot";
import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { LinkPreferencesAdoption } from "./LinkPreferencesAdoption.svelte";
import { SettingsCommits } from "./SettingsCommits.svelte";
import { SettingsControlViews } from "./SettingsControlViews";
import { SettingsSurfaceViews } from "./SettingsSurfaceViews";

/**
 * One Settings page the core describes, as its `SettingsPageContent` answers
 * it for this window's workspace: its groups and rows as this device offers
 * them now, which it asks again whenever the core publishes a change the
 * query declares, and what changing a row commits. It never decides which
 * row shows or what it says; the core does.
 */
export class SettingsPageModel {
    // #region Static Variables

    /** The pages the core describes; every other page of Settings is still drawn by hand. */
    private static readonly described: readonly SettingsDestination[] = [
        SettingsDestination.general,
        SettingsDestination.tabs,
    ];

    /** The features an operating system offers only from a version of its own that Windows has: none of them. */
    private static readonly systemFeatures: readonly OperatingSystemFeature[] = [];

    // #endregion

    // #region Variables

    private readonly answer: CoreAnswer<SettingsPageContent>;
    private readonly links: LinkPreferencesAdoption;

    /** What changing a row commits, and the question a confirmed commit asks. */
    public readonly commits: SettingsCommits;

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

    public constructor(session: Session, destination: SettingsDestination) {
        const workspaceId = session.workspaceId;
        const systemFeatures = SettingsPageModel.systemFeatures;
        this.links = new LinkPreferencesAdoption(session);
        this.commits = new SettingsCommits(session);
        this.surfaces = new SettingsSurfaceViews(session);
        this.controls = new SettingsControlViews(this);
        this.answer = new CoreAnswer(session, () =>
            this.links.isAdopted ? SettingsPageContent({ destination, workspaceId, systemFeatures }) : null,
        );
    }

    // #endregion

    // #region Actions - Pages

    /** Whether the core describes `destination`'s page, which this object then holds. */
    public static describes(destination: SettingsDestination): boolean {
        return SettingsPageModel.described.includes(destination);
    }

    /** Does what changing a row commits. */
    public commit(change: SettingsCommit): void {
        this.commits.commit(change);
    }

    // #endregion
}
