import { untrack } from "svelte";

import {
    AcknowledgeDownloads,
    AnswerDownloadApproval,
    AnswerDownloadDestination,
    DownloadDestination,
    type DownloadDestinationAsked,
    type DownloadRowAction,
    type DownloadState,
    type Intent,
    performDownloadDestination,
    PerformDownloadRowAction,
} from "@crest/contracts";

import type { Session } from "./boot";
import { DownloadedFile } from "./DownloadedFile";
import { useCoreVersion } from "./use-core";

/**
 * What a person does with downloads and how destination prompts are answered,
 * matching the Mac's `BrowserDownloadCenter` and `BrowserDownloadPrompts`: an
 * action chosen on a row goes to the core, which does what it does, and a
 * finished file goes to its destination through the shell.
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

    /** The person chose `action` on `download`'s row. */
    public perform(download: DownloadState, action: DownloadRowAction): void {
        void this.send(PerformDownloadRowAction({ downloadId: download.id, action }));
    }

    /** Hands a finished `download`'s file to `destination`, when the shell is here to take it. */
    public open(download: DownloadState, destination: DownloadDestination): void {
        const shell = this.session.shell;
        if (!shell || download.destination === null) return;
        performDownloadDestination(destination, new DownloadedFile(shell, download.destination));
    }

    /** Opens the finished file of the download `downloadId`. */
    public openFile(downloadId: string): void {
        this.openById(downloadId, DownloadDestination.open);
    }

    /** Shows the finished file of the download `downloadId` in Explorer. */
    public revealFile(downloadId: string): void {
        this.openById(downloadId, DownloadDestination.revealInExplorer);
    }

    private openById(downloadId: string, destination: DownloadDestination): void {
        const download = this.session.core.state.downloads.find((candidate) => candidate.id === downloadId);
        if (download) this.open(download, destination);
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
