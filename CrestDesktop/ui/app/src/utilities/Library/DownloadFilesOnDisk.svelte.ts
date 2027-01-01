import { untrack } from "svelte";

import type { Downloads } from "../../Downloads.svelte";

// #region Types

interface DownloadFilesOnDiskSource {
    /** The window's downloads, which ask the shell; none in development. */
    readonly downloads: Downloads | null;
    /** The downloads whose finished files are asked about. */
    readonly ids: readonly string[];
    /** Whether the person is looking at the files now, as with the pointer on the button, which asks again. */
    readonly isAttended: boolean;
}

// #endregion

/**
 * Which of the finished files the Library button piles up are still where
 * they were saved, as the Mac's `DownloadState.finishedFileURL` looks on
 * disk: a file moved or deleted since never lies on the pile. The shell
 * looks, by each download's identity (`Downloads.presentFiles`), whenever
 * the files change, the window comes back into use, or the person turns to
 * the button. Until it answers, and without a shell, every file counts as
 * there, so a new file piles up at once.
 */
export class DownloadFilesOnDisk {
    // #region Variables

    private readonly source: DownloadFilesOnDiskSource;
    private missing = $state.raw<ReadonlySet<string>>(new Set());
    private looks = $state(0);

    /** The identities asked about, as one text, so a batch that leaves them as they were asks nothing. */
    private readonly asked: string = $derived.by(() => this.source.ids.join(","));

    // #endregion

    // #region Constructors

    public constructor(source: DownloadFilesOnDiskSource) {
        this.source = source;
        $effect(() => this.look());
        $effect(() => {
            // The focus can come from an effect, as a question's does, which must not follow the count it changes.
            const again = (): void => untrack(() => void this.looks++);
            addEventListener("focus", again);
            return () => removeEventListener("focus", again);
        });
    }

    // #endregion

    // #region Actions - Files

    /** `ids` without those whose files are known to be gone. */
    public present(ids: readonly string[]): readonly string[] {
        const missing = this.missing;
        return missing.size === 0 ? ids : ids.filter((id) => !missing.has(id));
    }

    private look(): (() => void) | undefined {
        void this.looks;
        void this.source.isAttended;
        const downloads = this.source.downloads;
        const ids = this.asked ? this.asked.split(",") : [];
        if (!downloads || ids.length === 0) return undefined;
        const cancel = new AbortController();
        void downloads
            .presentFiles(ids, cancel.signal)
            .then((present) => {
                if (!cancel.signal.aborted) this.missing = new Set(ids.filter((id) => !present.has(id)));
            })
            .catch(() => undefined);
        return () => cancel.abort();
    }

    // #endregion
}
