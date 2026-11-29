import { performPlatformAction, type PlatformActionPerformer, type PlatformActionRequested } from "@crest/contracts";

// #region Types

/** Whether a window has the person's focus now, which a request that names no window asks. */
export interface WindowFocus {
    readonly isFocused: boolean;
}

/** The window this document draws: its id, what performs its platform actions, and its focus. */
interface AttachedWindow {
    readonly windowId: string;
    readonly performer: PlatformActionPerformer;
    readonly focus: WindowFocus;
}

// #endregion

/**
 * Hands each `PlatformActionRequested` the core publishes to the window that
 * must perform it, as the Mac's `PlatformActionRouter` does: once the batch
 * that carried it has been applied, so the window acts on the state the core
 * left. Each window is its own document with its own read model, so it holds
 * the one window it draws. A request for another window is that window's,
 * and one that names no window is performed only by the focused window, so
 * two windows never both perform it.
 */
export class PlatformActionDelivery {
    // #region Variables

    private readonly requested: PlatformActionRequested[] = [];
    private window: AttachedWindow | null = null;

    // #endregion

    // #region Actions - Windows

    /** Makes `performer` perform what the core asks of window `windowId`; answers the call that stops it. */
    public attach(windowId: string, performer: PlatformActionPerformer, focus: WindowFocus): () => void {
        const attached: AttachedWindow = { windowId, performer, focus };
        this.window = attached;
        return (): void => {
            if (this.window === attached) this.window = null;
        };
    }

    // #endregion

    // #region Actions - Delivery

    /** Keeps `change` until the batch that carried it has been applied. */
    public request(change: PlatformActionRequested): void {
        this.requested.push(change);
    }

    /**
     * Performs every request the batch just applied carried that is this
     * window's. A performer that fails reports its error without keeping the
     * rest of the batch's requests from their windows.
     */
    public deliver(): void {
        const due = this.requested.splice(0);
        const window = this.window;
        if (!window) return;
        for (const request of due) {
            if (!this.isFor(window, request)) continue;
            try {
                performPlatformAction(request.action, window.performer);
            } catch (error) {
                globalThis.reportError(error);
            }
        }
    }

    private isFor(window: AttachedWindow, request: PlatformActionRequested): boolean {
        return request.windowId === null ? window.focus.isFocused : request.windowId === window.windowId;
    }

    // #endregion
}
