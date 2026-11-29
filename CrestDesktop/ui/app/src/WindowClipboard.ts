import type { CopiedLink } from "@crest/contracts";
import type { ShellTransport } from "@crest/core-client";

import { copiedNotice, notices, urlCopiedNotice, type WindowNotice } from "./notices";

/**
 * The clipboard a window copies to, and the notice that says so, as the
 * Mac's `BrowserChromeState.copy` does. Crest's Chromium owns the clipboard
 * inside Crest; a development browser has its own. An address goes only as
 * the core's `CopiedLink` carries it, so it leaves Crest through Super Copy.
 */
export class WindowClipboard {
    // #region Variables

    private readonly shell: ShellTransport | null;

    // #endregion

    // #region Constructors

    public constructor(shell: ShellTransport | null) {
        this.shell = shell;
    }

    // #endregion

    // #region Actions - Copying

    /** Copies each link's address, one to a line. */
    public copyLinks(links: readonly CopiedLink[]): void {
        if (links.length === 0) return;
        this.copy(links.map((link) => link.cleanedUrl).join("\n"), urlCopiedNotice);
    }

    /** Copies a link as Markdown, as the core escaped it. */
    public copyMarkdown(link: CopiedLink): void {
        this.copy(link.markdown, urlCopiedNotice);
    }

    /** Copies plain text, such as a page's title or an answer the palette gives. */
    public copyText(text: string): void {
        if (text.length === 0) return;
        this.copy(text, copiedNotice);
    }

    private copy(text: string, notice: WindowNotice): void {
        const copied: Promise<unknown> = this.shell ? this.shell.copy(text) : navigator.clipboard.writeText(text);
        // A clipboard that refused the text says nothing was copied, as the notice would claim.
        void copied.then(
            () => notices.post(notice),
            () => undefined,
        );
    }

    // #endregion
}
