import type { SpaceState } from "@crest/contracts";

import heraldryCredits from "../../../../../CrestShared/Resources/HeraldicArtworkCredits.txt?raw";
import type { Session } from "../boot";
import { useCoreVersion } from "../use-core";
import { setSpaceLock } from "./space-access";
import { deletionPlan, runDeletion, type SpaceDeletionPlan, type SpaceDeletionRequest } from "./space-deletion";
import { applyGroupChange, joining, separating, type SpaceGroupChange } from "./space-groups";

/**
 * What a window asks the person before it changes one of its Spaces, as the
 * Mac's Space menus ask it: separating a Sub-Space from its primary, making a
 * Space a Sub-Space of another group, deleting a Space or a primary with its
 * Sub-Spaces, and asking the device's owner before a Space's lock comes off;
 * and the artwork's credits, which only say something. The core asks each of
 * the window (`ConfirmSeparateSpace`, `ConfirmJoinSpaceGroup`,
 * `ConfirmDeleteSpace`, `ConfirmDeleteSpaceWithSubSpaces`,
 * `BeginSpaceLockRemoval`, `ShowArtworkCredits`); one question shows at a time
 * over the window's cards, and a confirmed change runs once it has closed.
 */
export class SpaceQuestions {
    // #region Static Variables

    /** How long a confirmed change waits for its question to finish closing, since it redraws much of the window. */
    private static readonly closing = 140;

    // #endregion

    // #region Variables

    private readonly session: Session;
    private deleting = $state.raw<SpaceDeletionRequest | null>(null);
    private changing = $state.raw<SpaceGroupChange | null>(null);
    private showingCredits = $state(false);

    /** How a question's backdrop fades in and out, Motion's own fade for opacity. */
    public readonly backdropFade = { duration: 0.3, ease: [0.25, 0.1, 0.35, 1] } as const;

    /** The heraldic artwork's credits, as the Mac's Artwork Credits shows them. */
    public readonly credits = heraldryCredits.trim();

    /** Whether the artwork's credits show. */
    public get showsCredits(): boolean {
        return this.showingCredits;
    }

    /** The change to a Space's group the window asks the person to confirm, or null. */
    public get groupChange(): SpaceGroupChange | null {
        return this.changing;
    }

    /** What the deletion the window asks about removes, or null; it goes when its Space has gone. */
    public readonly deletion = $derived.by((): SpaceDeletionPlan | null => {
        const request = this.deleting;
        return request ? deletionPlan(request, this.spaces()) : null;
    });

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Asking

    /** Asks the person to confirm taking the Sub-Space `spaceId` out of its group. */
    public confirmSeparation(spaceId: string): void {
        const space = this.space(spaceId);
        const change = space ? separating(this.session, space, this.spaces()) : null;
        if (change) this.changing = change;
    }

    /** Asks the person to confirm making `spaceId` a Sub-Space of the group `primaryId` leads. */
    public confirmJoin(spaceId: string, primaryId: string): void {
        const space = this.space(spaceId);
        const group = this.space(primaryId);
        const change = space && group ? joining(this.session, space, group, this.spaces()) : null;
        if (change) this.changing = change;
    }

    /** Asks the person to confirm deleting `spaceId`, and with `includesSubSpaces`, the Sub-Spaces it leads. */
    public confirmDeletion(spaceId: string, includesSubSpaces: boolean): void {
        this.deleting = { spaceId, includesSubSpaces };
    }

    /**
     * Lets `spaceId` open freely again once the device's owner says so, as
     * the Mac's Lock Space asks Touch ID or the password before it turns off.
     */
    public removeLock(spaceId: string): void {
        const space = this.space(spaceId);
        if (space) void setSpaceLock(this.session, space, false);
    }

    /** Shows the artwork's credits. */
    public showCredits(): void {
        this.showingCredits = true;
    }

    // #endregion

    // #region Actions - Answers

    public closeCredits(): void {
        this.showingCredits = false;
    }

    /** The person confirmed the group change, which runs once its question has closed. */
    public confirmGroupChange(): void {
        const change = this.changing;
        this.changing = null;
        if (change) setTimeout(() => void applyGroupChange(this.session, change), SpaceQuestions.closing);
    }

    public cancelGroupChange(): void {
        this.changing = null;
    }

    /** The person confirmed the deletion, handing a primary's group to `successor`; it runs once its question has closed. */
    public delete(successor: string | null): void {
        const plan = this.deletion;
        const spaces = this.spaces();
        this.deleting = null;
        if (plan) setTimeout(() => void runDeletion(this.session, plan, spaces, successor), SpaceQuestions.closing);
    }

    public cancelDeletion(): void {
        this.deleting = null;
    }

    // #endregion

    // #region Actions - Spaces

    /** The workspace's Spaces in order, read as the core's batches change them. */
    private spaces(): SpaceState[] {
        useCoreVersion(this.session);
        const workspace = this.session.core.state.workspaces.get(this.session.workspaceId);
        return (workspace?.order ?? []).flatMap((id) => workspace?.spaces.get(id) ?? []);
    }

    private space(spaceId: string): SpaceState | undefined {
        return this.spaces().find((candidate) => candidate.id === spaceId);
    }

    // #endregion
}
