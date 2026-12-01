import { untrack } from "svelte";

import { type OfferedWindowAdopted, ReleasePage } from "@crest/contracts";

import { QuickWindowRequest } from "../quick-window/QuickWindowRequest";
import type { Session } from "../Session";

/**
 * Presents the windows pages asked for that the core adopted as Quick Window
 * pages, as the Mac's `BrowserPopupWindowPresentation` does: a sign-in popup
 * opens as a Quick Window over the window its opener is in, showing the
 * popup's own page, which keeps its opener and closes the window when it
 * closes itself. A window presents those its own pages asked for (`owns`);
 * every window's read model hears every adoption, so each forgets those it
 * leaves to another. One that could not open lets its page go.
 */
export class PopupWindowPresentation {
    // #region Variables

    private readonly session: Session;
    /** Whether the page that asked, by its identity, is one this window shows. */
    private readonly owns: (sourcePageId: string) => boolean;

    // #endregion

    // #region Constructors

    /** Starts presenting popups; make it while a component initializes. */
    public constructor(session: Session, owns: (sourcePageId: string) => boolean) {
        this.session = session;
        this.owns = owns;
        $effect(() => {
            void this.session.coreVersion;
            untrack(() => this.presentAdopted());
        });
    }

    // #endregion

    // #region Actions - Presenting

    private presentAdopted(): void {
        const adoptedWindows = this.session.state.adoptedWindows;
        for (const [pageId, adopted] of [...adoptedWindows]) {
            adoptedWindows.delete(pageId);
            if (adopted.windowId === this.session.windowId && this.owns(adopted.sourcePageId))
                void this.present(adopted);
        }
    }

    private async present(adopted: OfferedWindowAdopted): Promise<void> {
        const { core, shell } = this.session;
        const isPrivate = core.state.workspaces.get(adopted.workspaceId)?.kind.isPrivate ?? false;
        const request = new QuickWindowRequest({
            workspaceId: adopted.workspaceId,
            windowId: adopted.windowId,
            spaceId: adopted.spaceId,
            isPrivate,
            pageId: adopted.pageId,
            input: adopted.url,
        });
        if (shell && (await request.open(shell).catch(() => false))) return;
        await core.send(ReleasePage({ pageId: adopted.pageId, keepsState: false })).catch(() => undefined);
    }

    // #endregion
}
