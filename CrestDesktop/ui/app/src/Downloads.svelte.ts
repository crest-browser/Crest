import { untrack } from "svelte";

import {
    AcknowledgeDownloads,
    AnswerDownloadApproval,
    AnswerDownloadDestination,
    CancelDownload,
    type DownloadDestination,
    type DownloadDestinationAsked,
    DownloadDestinationKinds,
    type DownloadRowAction,
    DownloadRowActionKinds,
    type DownloadState,
    type Intent,
    PauseDownload,
    RemoveDownload,
    RestartDownload,
    ResumeDownload,
} from "@crest/contracts";
import type { DownloadPrompt, ShellTransport } from "@crest/core-client";

import type { Session } from "./boot";
import { useCoreVersion } from "./use-core";

// #region Types

type DownloadPromptHandlers = {
    readonly [K in DownloadPrompt["$kind"]]: (prompt: Extract<DownloadPrompt, { $kind: K }>) => void;
};

// #endregion

/**
 * What a person does with downloads and how destination prompts are answered,
 * matching the Mac's `BrowserDownloadCenter` and `BrowserDownloadPrompts`:
 * every state change is an intent to the core, and finished files open through
 * the shell.
 */
export class Downloads {
    // #region Static Variables

    private static readonly canceledMessage = "Canceled.";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly handledPrompts = new Set<string>();
    private readonly promptHandlers: DownloadPromptHandlers;
    private readonly actionHandlers: Readonly<Record<DownloadRowActionKinds, (download: DownloadState) => void>>;
    private readonly destinationHandlers: Readonly<Record<DownloadDestinationKinds, (download: DownloadState) => void>>;

    /** The shell that opens and shows finished files. */
    public get shell(): ShellTransport | null {
        return this.session.shell;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
        this.promptHandlers = {
            DownloadDestinationAsked: (prompt) => this.answerDestination(prompt),
            DownloadApprovalAsked: () => undefined,
        };
        this.actionHandlers = {
            [DownloadRowActionKinds.Retry]: (download) => this.retry(download),
            [DownloadRowActionKinds.Cancel]: (download) => this.cancel(download),
            [DownloadRowActionKinds.Open]: () => undefined,
            [DownloadRowActionKinds.Remove]: (download) => this.remove(download),
            [DownloadRowActionKinds.Pause]: (download) => this.pause(download),
            [DownloadRowActionKinds.Resume]: (download) => this.resume(download),
        };
        this.destinationHandlers = {
            [DownloadDestinationKinds.Open]: (download) => this.open(download),
            [DownloadDestinationKinds.Reveal]: (download) => this.show(download),
            [DownloadDestinationKinds.QuickLook]: () => undefined,
            [DownloadDestinationKinds.Share]: () => undefined,
            [DownloadDestinationKinds.Files]: () => undefined,
        };
        $effect(() => this.syncDestinationPrompts());
    }

    // #endregion

    // #region Actions - Queries

    /** A profile's downloads, newest first. */
    public of(profileId: string): readonly DownloadState[] {
        return this.session.core.state.downloads.filter((download) => download.profileId === profileId);
    }

    // #endregion

    // #region Actions - Intents

    /** Performs a core `DownloadRowAction` on `download`. */
    public performAction(download: DownloadState, action: DownloadRowAction): void {
        this.actionHandlers[action.kind](download);
    }

    /** Sends a finished `download` to a core `DownloadDestination`. */
    public openDestination(download: DownloadState, destination: DownloadDestination): void {
        this.destinationHandlers[destination.kind](download);
    }

    public pause(download: DownloadState): void {
        if (download.canPause) void this.send(PauseDownload({ downloadId: download.id }));
    }

    public resume(download: DownloadState): void {
        if (download.canResume) void this.send(ResumeDownload({ downloadId: download.id }));
    }

    public cancel(download: DownloadState): void {
        if (download.phase.isLive) {
            void this.send(CancelDownload({ downloadId: download.id, message: Downloads.canceledMessage }));
        }
    }

    public retry(download: DownloadState): void {
        if (download.phase.canRetry) void this.send(RestartDownload({ downloadId: download.id }));
    }

    /** Clears a record whose download ended; the engine's own list lets it go too. */
    public remove(download: DownloadState): void {
        if (!download.phase.isLive) void this.send(RemoveDownload({ downloadId: download.id }));
    }

    public open(download: DownloadState): void {
        if (download.phase.isComplete && download.destination) {
            void this.session.shell?.openDownload(download.destination);
        }
    }

    public show(download: DownloadState): void {
        if (download.destination) void this.session.shell?.showDownload(download.destination);
    }

    /** The person saw a profile's downloads, so its badge clears. */
    public acknowledge(profileId: string): void {
        void this.send(AcknowledgeDownloads({ profileId }));
    }

    public approve(promptId: string, approved: boolean): void {
        void this.send(AnswerDownloadApproval({ promptId, approved }));
    }

    private send(intent: Intent): Promise<unknown> {
        // A refused intent changes nothing: the download moved on meanwhile.
        return this.session.core.send(intent).catch(() => undefined);
    }

    // #endregion

    // #region Actions - Destination prompts

    private syncDestinationPrompts(): void {
        useCoreVersion(this.session);
        untrack(() => {
            if (!this.session.shell) return;
            for (const prompt of this.session.core.state.downloadPrompts.values()) {
                this.dispatchPrompt(prompt);
            }
        });
    }

    private dispatchPrompt<P extends DownloadPrompt>(prompt: P): void {
        const handler = this.promptHandlers[prompt.$kind] as (value: P) => void;
        handler(prompt);
    }

    private answerDestination(prompt: DownloadDestinationAsked): void {
        const shell = this.session.shell;
        if (!shell || this.handledPrompts.has(prompt.promptId)) return;
        this.handledPrompts.add(prompt.promptId);
        void shell
            .downloadDestination(prompt.promptId, prompt.suggestedFilename, prompt.forcesPrompt)
            .then((answer) => {
                if ("taken" in answer) return;
                return this.session.core.send(
                    AnswerDownloadDestination({ promptId: prompt.promptId, path: answer.path }),
                );
            })
            .catch(() => undefined);
    }

    // #endregion
}
