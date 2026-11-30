import { createSubscriber } from "svelte/reactivity";

import {
    BeginUnlockingSpace,
    FinishUnlockingSpace,
    SpaceAccessLabel,
    SpaceQuestionLabel,
    type SpaceState,
    TextFormat,
} from "@crest/contracts";
import { CoreRejection, type CrestCore } from "@crest/core-client";

import type { Session } from "../Session";
import { WindowNotices } from "../WindowNotices";
import { SpaceInactivityLock } from "./SpaceInactivityLock";
import { SpaceUnlockRejection } from "./SpaceUnlockRejection";
import { SpaceVerification } from "./SpaceVerification";

/** Coordinates device authentication with the core's Space grants, as BrowserSpaceAccessController does. */
export class SpaceAccess {
    // #region Static Variables

    private static readonly busyRejection = new SpaceUnlockRejection();

    private static readonly failureNames = new Map<SpaceAccessLabel, string>([
        [SpaceAccessLabel.authenticationDenied, "denied"],
        [SpaceAccessLabel.authenticationUnavailable, "unavailable"],
    ]);

    /** The access ledger shared by this window's Space surfaces. */
    public static readonly shared = new SpaceAccess(TextFormat.shared);

    // #endregion

    // #region Variables

    private readonly format: TextFormat;
    private readonly listeners = new Set<() => void>();
    private readonly trackFailure: () => void;
    private failure: { readonly spaceId: string; readonly reason: SpaceAccessLabel } | null = null;

    /** The core's failure copy indexed by the names used by the locked Space views. */
    public readonly failureMessages: Readonly<Record<string, string>> = Object.fromEntries(
        [...SpaceAccess.failureNames].map(([reason, name]) => [name, reason.text]),
    );

    // #endregion

    // #region Constructors

    /** Follows presentation changes to the last unlock attempt and formats its lock prompts. */
    public constructor(format: TextFormat) {
        this.format = format;
        this.trackFailure = createSubscriber((update) => {
            this.listeners.add(update);
            return () => {
                this.listeners.delete(update);
            };
        });
    }

    // #endregion

    // #region Actions - Grants

    /** Whether the Space requires a grant the core has not published for it. */
    public isLocked(core: CrestCore, space: SpaceState): boolean {
        return space.settings.requiresAuthentication && core.state.spaceAccess.get(space.id)?.isUnlocked !== true;
    }

    /** Whether the core is waiting for owner verification, optionally for this Space. */
    public isAuthenticating(core: CrestCore, spaceId?: string): boolean {
        if (spaceId) return core.state.spaceAccess.get(spaceId)?.isAuthenticating === true;
        return [...core.state.spaceAccess.values()].some((access) => access.isAuthenticating);
    }

    /** The last failed unlock's label, only for the Space it was trying to open. */
    public useAccessFailure(spaceId: string): string | null {
        this.trackFailure();
        const failure = this.failure;
        return failure?.spaceId === spaceId ? (SpaceAccess.failureNames.get(failure.reason) ?? null) : null;
    }

    /** Asks the platform to verify the owner, and lets the core decide whether to grant access. */
    public async unlockSpace(
        session: Session,
        space: SpaceState,
        reason?: string,
        relockedMessage?: string,
    ): Promise<boolean> {
        const { core } = session;
        if (!this.isLocked(core, space)) return true;
        if (!session.shell) {
            this.setFailure(space.id, SpaceAccessLabel.authenticationUnavailable);
            return false;
        }
        const requestId = crypto.randomUUID();
        try {
            await core.send(BeginUnlockingSpace({ workspaceId: session.workspaceId, spaceId: space.id, requestId }));
        } catch (error) {
            // This rejection carries only its wire tag and has no generated visitor.
            if (error instanceof CoreRejection && SpaceAccess.busyRejection.respond(error.rejection)) return false;
            this.setFailure(space.id, SpaceAccessLabel.authenticationUnavailable);
            return false;
        }
        if (!this.isAuthenticating(core, space.id)) return core.state.spaceAccess.get(space.id)?.isUnlocked === true;
        this.setFailure(space.id, null);
        const verification = SpaceVerification.named(
            await session.shell.verifyOwner(
                reason ?? this.format.format(SpaceQuestionLabel.unlockReason.text, [space.settings.name]),
            ),
        );
        const authenticated = verification.authenticated;
        const answered = await core.send(FinishUnlockingSpace({ spaceId: space.id, requestId, authenticated })).then(
            () => true,
            () => false,
        );
        if (!answered) {
            if (authenticated) {
                const message =
                    relockedMessage ?? this.format.format(SpaceQuestionLabel.spaceRelocked.text, [space.settings.name]);
                WindowNotices.shared.postFailure(message);
            }
            return false;
        }
        if (verification.failure) {
            this.setFailure(space.id, verification.failure);
            return false;
        }
        return true;
    }

    private setFailure(spaceId: string, reason: SpaceAccessLabel | null): void {
        if (
            reason === null
                ? this.failure === null
                : this.failure?.spaceId === spaceId && this.failure.reason === reason
        )
            return;
        this.failure = reason === null ? null : { spaceId, reason };
        for (const listener of this.listeners) listener();
    }

    // #endregion

    // #region Actions - Activity

    /** Locks protected Spaces when the app goes inactive and returns the listener's cleanup. */
    public lockWhenCrestInactive(session: Session): () => void {
        const shell = session.shell;
        if (!shell || typeof BroadcastChannel === "undefined") return () => {};
        return new SpaceInactivityLock(session.core, shell, new BroadcastChannel("crest-window-activity")).listen();
    }

    // #endregion
}
