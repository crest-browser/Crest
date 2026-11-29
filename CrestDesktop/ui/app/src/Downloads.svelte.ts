import { untrack } from "svelte";

import {
    AcknowledgeDownloads,
    AnswerDownloadApproval,
    AnswerDownloadDestination,
    type DownloadDestinationAsked,
    type DownloadState,
    type Intent,
} from "@crest/contracts";

import type { Session } from "./boot";
import { DownloadedFile } from "./DownloadedFile";
import { useCoreVersion } from "./use-core";

/**
 * What a person does with downloads and how destination prompts are answered,
 * matching the Mac's `BrowserDownloadCenter` and `BrowserDownloadPrompts`: a
 * finished file goes where the core asks the window to take it (`OpenDownloadFile`,
 * `RevealDownloadInFolder`) through the shell.
 */
export class Downloads {
    // #region Variables

    private readonly session: Session;
    private readonly handledPrompts = new Set<string>();

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
        $effect(() => this.answerDestinationPrompts());
    }

    // #endregion

    // #region Actions - Queries

    /** A profile's downloads, newest first. */
    public of(profileId: string): readonly DownloadState[] {
        return this.session.core.state.downloads.filter((download) => download.profileId === profileId);
    }

    // #endregion

    // #region Actions - Intents

    /** Opens the finished file of the download `downloadId`. */
    public openFile(downloadId: string): void {
        this.file(downloadId)?.open();
    }

    /** Shows the finished file of the download `downloadId` in Explorer. */
    public revealFile(downloadId: string): void {
        this.file(downloadId)?.reveal();
    }

    /** The saved file of the download `downloadId`, once it has one and the shell is here to take it. */
    private file(downloadId: string): DownloadedFile | null {
        const shell = this.session.shell;
        const path = this.session.core.state.downloads.find((candidate) => candidate.id === downloadId)?.destination;
        return shell && path ? new DownloadedFile(shell, path) : null;
    }

    /** The person saw a profile's downloads, so its badge clears. */
    public acknowledge(profileId: string): void {
        void this.send(AcknowledgeDownloads({ profileId }));
    }

    /** Answers the approval prompt `promptId`, which `DownloadApproval` asks. */
    public approve(promptId: string, approved: boolean): void {
        void this.send(AnswerDownloadApproval({ promptId, approved }));
    }

    private send(intent: Intent): Promise<unknown> {
        // A refused intent changes nothing: the download moved on meanwhile.
        return this.session.core.send(intent).catch(() => undefined);
    }

    // #endregion

    // #region Actions - Destination prompts

    private answerDestinationPrompts(): void {
        useCoreVersion(this.session);
        untrack(() => {
            if (!this.session.shell) return;
            for (const prompt of this.session.core.state.downloadDestinationPrompts.values()) {
                this.answerDestination(prompt);
            }
        });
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
