import {
    type BeginSpaceLockRemoval,
    type ConfirmDeleteSpace,
    type ConfirmDeleteSpaceWithSubSpaces,
    type ConfirmJoinSpaceGroup,
    type ConfirmSeparateSpace,
    type Intent,
    messageOfRejection,
    type SettingsConfirmedCommit,
    type SpaceDeletionSuccessor,
    type SpaceState,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import heraldryCredits from "../../../../../CrestShared/Resources/HeraldicArtworkCredits.txt?raw";
import type { Session } from "../boot";
import { failureNotice, notices } from "../notices";
import { useCoreVersion } from "../use-core";
import { unlockSpace } from "./space-access";
import { SpaceErasure } from "./SpaceErasure";

// #region Types

/** A Space group change the core asked the window to confirm. */
export interface PendingGroupChange {
    readonly spaceId: string;
    readonly unlockingSpaceIds: readonly string[];
    readonly question: SettingsConfirmedCommit;
    readonly updateNotice: string | null;
}

/** A Space deletion the core asked the window to confirm. */
export interface PendingDeletion {
    readonly spaceId: string;
    readonly unlockingSpaceIds: readonly string[];
    readonly question: SettingsConfirmedCommit;
    readonly successors: readonly SpaceDeletionSuccessor[];
}

// #endregion

/**
 * Presents the Space questions the core asks of this window (`ConfirmSeparateSpace`,
 * `ConfirmJoinSpaceGroup`, `ConfirmDeleteSpace`, `ConfirmDeleteSpaceWithSubSpaces`,
 * `BeginSpaceLockRemoval`, `ShowArtworkCredits`) and sends back the concrete intent
 * the core supplied when the person confirms, matching the Mac's
 * `BrowserSpaceGroupConfirmations`.
 */
export class SpaceQuestions {
    // #region Static Variables

    /** How long a confirmed change waits for its question to finish closing, since it redraws much of the window. */
    private static readonly closing = 140;

    /** Device-local key remembering that the first-group update notice has already been shown. */
    private static readonly updateNoticeShown = "crest.subSpaces.updateNoticeShown";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly erasure: SpaceErasure;
    private pendingGroupChange = $state.raw<PendingGroupChange | null>(null);
    private pendingDeletion = $state.raw<PendingDeletion | null>(null);
    private showingCredits = $state(false);

    /** How a question's backdrop fades in and out, Motion's own fade for opacity. */
    public readonly backdropFade = { duration: 0.3, ease: [0.25, 0.1, 0.35, 1] } as const;

    /** The heraldic artwork's credits, as the Mac's Artwork Credits shows them. */
    public readonly credits = heraldryCredits.trim();

    /** Whether the artwork's credits show. */
    public get showsCredits(): boolean {
        return this.showingCredits;
    }

    /** The group change the window asks the person to confirm, or null once its Space is gone. */
    public readonly groupChange = $derived.by((): PendingGroupChange | null => {
        const pending = this.pendingGroupChange;
        return pending && this.space(pending.spaceId) ? pending : null;
    });

    /** The deletion the window asks the person to confirm, or null once its Space is gone. */
    public readonly deletion = $derived.by((): PendingDeletion | null => {
        const pending = this.pendingDeletion;
        if (!pending || !this.space(pending.spaceId)) return null;
        if (pending.successors.length === 0) return pending;
        const live = pending.successors.filter((candidate) => this.space(candidate.spaceId) !== undefined);
        return live.length > 0 ? { ...pending, successors: live } : null;
    });

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
        this.erasure = new SpaceErasure(session);
    }

    // #endregion

    // #region Actions - Asking

    /** Presents the core's confirmation for separating a Sub-Space from its group. */
    public confirmSeparation(action: ConfirmSeparateSpace): void {
        this.pendingGroupChange = {
            spaceId: action.spaceId,
            unlockingSpaceIds: action.unlockingSpaceIds,
            question: action.question,
            updateNotice: null,
        };
    }

    /** Presents the core's confirmation for making a Space a Sub-Space of another group. */
    public confirmJoin(action: ConfirmJoinSpaceGroup): void {
        this.pendingGroupChange = {
            spaceId: action.spaceId,
            unlockingSpaceIds: action.unlockingSpaceIds,
            question: action.question,
            updateNotice: action.updateNotice,
        };
    }

    /** Presents the core's confirmation for deleting one Space. */
    public confirmDeletion(action: ConfirmDeleteSpace): void {
        this.pendingDeletion = {
            spaceId: action.spaceId,
            unlockingSpaceIds: action.unlockingSpaceIds,
            question: action.question,
            successors: action.successors,
        };
    }

    /** Presents the core's confirmation for deleting a primary Space together with its Sub-Spaces. */
    public confirmGroupDeletion(action: ConfirmDeleteSpaceWithSubSpaces): void {
        this.pendingDeletion = {
            spaceId: action.spaceId,
            unlockingSpaceIds: [],
            question: action.question,
            successors: [],
        };
    }

    /** Authenticates the device owner and sends the core's lock-removal intent. */
    public removeLock(action: BeginSpaceLockRemoval): void {
        void this.unlockAndRemoveLock(action);
    }

    /** Shows the artwork's credits. */
    public showCredits(): void {
        this.showingCredits = true;
    }

    /** Resumes Space deletions a previous launch began. */
    public resumeDeletions(): void {
        void this.erasure.finishAll();
    }

    // #endregion

    // #region Actions - Answers

    public closeCredits(): void {
        this.showingCredits = false;
    }

    /** The person confirmed the group change, which runs once its question has closed. */
    public confirmGroupChange(): void {
        const change = this.groupChange;
        this.pendingGroupChange = null;
        if (change) setTimeout(() => void this.applyGroupChange(change), SpaceQuestions.closing);
    }

    public cancelGroupChange(): void {
        this.pendingGroupChange = null;
    }

    /** The person confirmed the deletion with `intent`; it runs once its question has closed. */
    public delete(intent: Intent): void {
        const pending = this.deletion;
        this.pendingDeletion = null;
        if (pending) setTimeout(() => void this.applyDeletion(pending, intent), SpaceQuestions.closing);
    }

    public cancelDeletion(): void {
        this.pendingDeletion = null;
    }

    // #endregion

    // #region Actions - Committing

    private async applyGroupChange(change: PendingGroupChange): Promise<void> {
        if (!(await this.unlockAll(change.unlockingSpaceIds))) return;
        try {
            await this.session.core.send(change.question.intent);
            if (change.updateNotice !== null) this.showUpdateNoticeIfDue(change.updateNotice);
        } catch (error: unknown) {
            const reason = error instanceof CoreRejection ? messageOfRejection(error.rejection) : null;
            notices.post(failureNotice(reason ?? "Crest couldn’t change the Space’s group."));
        }
    }

    private async applyDeletion(pending: PendingDeletion, intent: Intent): Promise<void> {
        if (!(await this.unlockAll(pending.unlockingSpaceIds))) return;
        try {
            await this.erasure.finishAfter(intent);
        } catch (error: unknown) {
            const reason =
                error instanceof CoreRejection
                    ? messageOfRejection(error.rejection)
                    : error instanceof Error
                      ? error.message
                      : null;
            notices.post(
                failureNotice(
                    `${reason ?? "Crest couldn’t delete the Space."} The Space was kept so you can try again.`,
                ),
            );
        }
    }

    private async unlockAndRemoveLock(action: BeginSpaceLockRemoval): Promise<void> {
        const space = this.space(action.spaceId);
        if (!space) return;
        if (!(await unlockSpace(this.session, space, action.reason, action.relockedMessage))) return;
        try {
            await this.session.core.send(action.intent);
        } catch {
            notices.post(failureNotice(action.failureMessage));
        }
    }

    private async unlockAll(spaceIds: readonly string[]): Promise<boolean> {
        for (const spaceId of spaceIds) {
            const space = this.space(spaceId);
            if (!space || !(await unlockSpace(this.session, space))) return false;
        }
        return true;
    }

    private showUpdateNoticeIfDue(message: string): void {
        try {
            if (localStorage.getItem(SpaceQuestions.updateNoticeShown)) return;
            localStorage.setItem(SpaceQuestions.updateNoticeShown, "1");
        } catch {
            return;
        }
        notices.post({ message, symbol: "arrow.down.circle" });
    }

    private space(spaceId: string): SpaceState | undefined {
        useCoreVersion(this.session);
        return this.session.core.state.workspaces.get(this.session.workspaceId)?.spaces.get(spaceId);
    }

    // #endregion
}
