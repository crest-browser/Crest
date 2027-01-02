import {
    type ButtonPrompt,
    EngineKind,
    ExtensionRemovalQuestion,
    performPromptSurface,
    type PromptSurfacePerformer,
    RefreshStoreListing,
    type SpaceState,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import { ExtensionRemovalConfirmation } from "./ExtensionRemovalConfirmation";
import type { ExtensionStore } from "./ExtensionStore";
import type { Session } from "./Session";
import { ExtensionRegistry } from "./settings/ExtensionRegistry";
import type { SpaceSettingsCommits } from "./settings/SpaceSettingsCommits.svelte";
import { WindowQuestions } from "./shell/questions/WindowQuestions.svelte";

// #region Types

export interface ExtensionRemovalSource {
    readonly pageId?: string;
    readonly owner?: SpaceSettingsCommits;
}

interface ExtensionRemoval extends ExtensionRemovalSource {
    readonly spaceId: string;
    readonly extensionId: string;
}

// #endregion

/** Asks the core how to remove one extension and presents its question in the window. */
export class ExtensionRemovalRequest implements PromptSurfacePerformer {
    // #region Variables

    private readonly profileId: string | undefined;

    /** The profile which owned the request, even when another profile has the same extension. */
    public get current(): SpaceState | undefined {
        const { owner, spaceId } = this.removal;
        if (owner) return owner.current;
        const space = this.session.state.space(this.session.workspaceId, spaceId);
        if (!space || space.isLocked || space.isDeleting || space.profileId !== this.profileId) return;
        return space;
    }

    /** The window the question belongs to. */
    public readonly session: Session;

    /** The profile's Space, extension and optional listing that requested the removal. */
    public readonly removal: ExtensionRemoval;

    /** The extension store that reports refusals. */
    public readonly store: ExtensionStore;

    // #endregion

    // #region Constructors

    /** The new request, before the core answers it. */
    public constructor(session: Session, removal: ExtensionRemoval, store: ExtensionStore) {
        this.session = session;
        this.removal = removal;
        this.profileId = session.core.state.space(session.workspaceId, removal.spaceId)?.profileId;
        this.store = store;
    }

    // #endregion

    // #region Actions - Asking

    /** Loads an as-yet unlisted profile and asks its removal question. */
    public async ask(): Promise<void> {
        const { core } = this.session;
        const { spaceId, extensionId } = this.removal;
        const space = this.current;
        if (!space) return;
        try {
            if (!core.state.installedExtensions.has(space.profileId)) {
                await ExtensionRegistry.of(this.session).list(space);
                if (!this.current) return;
            }
            const surface = await core.query(
                ExtensionRemovalQuestion({ spaceId, engine: EngineKind.chromium, extensionId }),
            );
            if (this.current) performPromptSurface(surface, this);
        } catch (error: unknown) {
            if (!(error instanceof CoreRejection)) throw error;
            this.store.reportRefusal(error);
            this.restateListing();
        }
    }

    /** Passes the core's button question to the window's single question sheet. */
    public buttonPrompt(prompt: ButtonPrompt): void {
        const { display } = prompt;
        const confirm = display.actions.find((action) => action.isDestructive);
        const cancel = display.actions.find((action) => action.answersEscape);
        if (!confirm || !cancel) this.unexpected();
        const question = new ExtensionRemovalConfirmation(this, display, confirm, cancel);
        if (this.removal.owner) this.removal.owner.present(question);
        else WindowQuestions.of(this.session)?.ask(question);
    }

    /** Removal does not ask for an anchored permission. */
    public anchoredPermissionPrompt(): never {
        return this.unexpected();
    }

    /** Removal does not ask for install consent. */
    public extensionConsentPrompt(): never {
        return this.unexpected();
    }

    /** Removal does not ask for a file destination. */
    public fileDestinationPrompt(): never {
        return this.unexpected();
    }

    /** Removal does not ask for text. */
    public scriptTextPrompt(): never {
        return this.unexpected();
    }

    /** Removal does not ask for sign-in. */
    public signInPrompt(): never {
        return this.unexpected();
    }

    private unexpected(): never {
        throw new Error("Expected the core's extension removal button question");
    }

    /** Restates the requesting listing's button after the question settles. */
    public restateListing(): void {
        const { pageId } = this.removal;
        if (pageId) void this.session.core.request(RefreshStoreListing({ pageId }));
    }

    // #endregion
}
