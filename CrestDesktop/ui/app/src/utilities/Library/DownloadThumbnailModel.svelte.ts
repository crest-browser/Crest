import type { DownloadRowPresentation } from "@crest/contracts";
import type { ShellDownloadPicture, ShellPictureSize } from "@crest/core-client";

import type { Downloads } from "../../Downloads.svelte";

// #region Types

interface DownloadThumbnailSource {
    readonly presentation: DownloadRowPresentation;
    readonly downloads: Downloads | null;
}

// #endregion

/**
 * A download as a Library tile pictures it, as the Mac's
 * `BrowserDownloadThumbnail` does in its tile style: the finished file's own
 * picture as the system draws it, or its icon where it has none, and its
 * kind or phase while it arrives. Pictures already drawn are kept, by file
 * and size, so a Library shown again shows them at once.
 */
export class DownloadThumbnailModel {
    // #region Static Variables

    /** The size the system is asked to draw a tile's picture at, the Mac's. */
    private static readonly requestSize = { width: 240, height: 168 };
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

    /** The finished file as it stands at its destination, at the size and scale asked, or null before it is. */
    private get key(): string | null {
        const download = this.source.presentation.download;
        if (!download.phase.isComplete || !download.destination) return null;
        const { width, height } = DownloadThumbnailModel.requestSize;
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
        const size: ShellPictureSize = { ...DownloadThumbnailModel.requestSize, scale: devicePixelRatio };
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
