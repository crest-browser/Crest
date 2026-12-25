import { DownloadFileKind, type DownloadRowPresentation } from "@crest/contracts";
import type { ShellDownloadPicture } from "@crest/core-client";

import type { Downloads } from "../../Downloads.svelte";
import type { DownloadThumbnailStyle } from "./DownloadThumbnailStyle";

// #region Types

interface DownloadThumbnailSource {
    readonly presentation: DownloadRowPresentation;
    readonly style: DownloadThumbnailStyle;
    readonly downloads: Downloads | null;
}

// #endregion

/**
 * A download as its row, tile or the Library button's corner pictures it, as
 * the Mac's `BrowserDownloadThumbnail`: the finished file's own picture as
 * the system draws it, whole and in its own proportions, a text file's laid
 * on the page it would print on, or its icon where it has none, and its kind
 * or phase while it arrives. Pictures already drawn are kept, by file and
 * size, so a list shown again shows them at once.
 */
export class DownloadThumbnailModel {
    // #region Static Variables

    private static readonly drawnLimit = 200;
    private static readonly drawn = new Map<string, ShellDownloadPicture>();

    // #endregion

    // #region Variables

    private readonly source: DownloadThumbnailSource;
    private asked = $state.raw<ShellDownloadPicture | null>(null);

    /** The picture the system drew of the finished file, once it has. */
    public get picture(): ShellDownloadPicture | null {
        return this.asked ?? DownloadThumbnailModel.drawn.get(this.key ?? "") ?? null;
    }

    /** The symbol shown before there is a picture: the phase's, or the file's kind. */
    public get glyph(): string {
        return this.source.presentation.phaseSymbol ?? this.source.presentation.fileKind.symbol;
    }

    /** Whether the file is text, which the system draws square, so it lies on the page it would print on. */
    public get isPage(): boolean {
        return this.source.presentation.fileKind === DownloadFileKind.text;
    }

    /** The finished file as it stands at its destination, at the size and scale asked, or null before it is. */
    private get key(): string | null {
        const download = this.source.presentation.download;
        if (!download.phase.isComplete || !download.destination) return null;
        const { width, height } = this.source.style.requestSize(1);
        return `${download.id}|${download.destination}|${width}x${height}@${devicePixelRatio}`;
    }

    // #endregion

    // #region Constructors

    public constructor(source: DownloadThumbnailSource) {
        this.source = source;
        $effect(() => this.draw());
    }

    // #endregion

    // #region Actions - Drawing

    private draw(): (() => void) | undefined {
        const key = this.key;
        const downloads = this.source.downloads;
        this.asked = null;
        if (!key || !downloads || DownloadThumbnailModel.drawn.has(key)) return undefined;
        const size = this.source.style.requestSize(devicePixelRatio);
        const cancel = new AbortController();
        void downloads
            .picture(this.source.presentation.download.id, size, cancel.signal)
            .then((picture) => {
                if (cancel.signal.aborted || !picture) return;
                DownloadThumbnailModel.keep(key, picture);
                this.asked = picture;
            })
            .catch(() => undefined);
        return () => cancel.abort();
    }

    private static keep(key: string, picture: ShellDownloadPicture): void {
        const drawn = DownloadThumbnailModel.drawn;
        if (drawn.size >= DownloadThumbnailModel.drawnLimit) drawn.delete(drawn.keys().next().value ?? "");
        drawn.set(key, picture);
    }

    // #endregion
}
