import {
    type BrowsingDataClearing,
    type Intent,
    type SettingsSpaceTabContent,
    SettingsSpaceTabEdit,
    type SpaceState,
    type WebsiteDataRemoval,
} from "@crest/contracts";

import type { Session } from "../Session";
import { SpaceAccess } from "../spaces/SpaceAccess";
import { WindowSettingsCommits } from "./WindowSettingsCommits.svelte";

/** The tab, Space and profile the person opened own every pending choice, prompt and system dialog. */
export class SpaceSettingsCommits extends WindowSettingsCommits {
    // #region Variables

    private readonly shown: () => SpaceState;
    public readonly profileId: string;
    public readonly spaceId: string;

    public get current(): SpaceState | undefined {
        if (!super.isCurrent) return;
        const shown = this.shown();
        if (shown.id !== this.spaceId || shown.profileId !== this.profileId) return;
        const space = this.session.state.space(this.session.workspaceId, this.spaceId);
        if (
            !space ||
            space.profileId !== this.profileId ||
            space.isDeleting ||
            SpaceAccess.shared.isLocked(this.session.core, space)
        )
            return;
        return space;
    }

    public override get isCurrent(): boolean {
        return this.current !== undefined;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, page: SettingsSpaceTabContent, shown: () => SpaceState) {
        const { tab, workspaceId, spaceId } = page;
        const { profileId } = shown();
        super(session, workspaceId, (edit) => SettingsSpaceTabEdit({ tab, workspaceId, spaceId, profileId, edit }));
        this.shown = shown;
        this.profileId = profileId;
        this.spaceId = spaceId;
    }

    // #endregion

    // #region Actions - Editing

    /** Even a direct edit needs the core to verify the Space still owns the profile. */
    protected override accepted(edit: Intent): Promise<boolean> {
        return this.request(edit);
    }

    /** Privacy controls follow their own deletion request to completion. */
    public async askRemoval(
        question: BrowsingDataClearing | WebsiteDataRemoval,
        perform: (intent: Intent) => void,
    ): Promise<void> {
        await this.resolve(question, perform);
    }

    // #endregion
}
