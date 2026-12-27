import type { CoreState, ShellTransport } from "@crest/core-client";

import { SpaceInactivityLock } from "../spaces/SpaceInactivityLock";

// #region Types

/** A request as the shell keeps it, in JSON, before it is read. */
interface QuickWindowRequestPayload {
    readonly workspaceId?: unknown;
    readonly windowId?: unknown;
    readonly spaceId?: unknown;
    readonly isPrivate?: unknown;
    readonly pageId?: unknown;
    readonly input?: unknown;
    readonly sizeShare?: unknown;
    readonly remembersPlacement?: unknown;
}

// #endregion

/**
 * What a Quick Window shows, as the window that opens it describes it, the
 * Mac's `BrowserQuickWindowRequest`: the Space it browses, the browser window
 * its pages open beside, and either the page the core adopted for a window a
 * page asked for or what the person asked it to open. The shell keeps it as
 * JSON and hands it back to the Quick Window's own interface (`hello.quick`).
 */
export class QuickWindowRequest {
    // #region Variables

    /** The workspace whose Space the window browses, as the core names it. */
    public readonly workspaceId: string;

    /** The browser window beside this Quick Window, if it opened beside one. */
    public readonly windowId: string | null;

    public readonly spaceId: string;

    /** Whether the workspace is private browsing, whose Spaces only the private window's read model holds. */
    public readonly isPrivate: boolean;

    /** The page the core adopted for a window a page asked for, which the window shows as it is. */
    public readonly pageId: string | null;

    /** What the window opens, an address or words to search for, or null for an empty Quick Window. */
    public readonly input: string | null;

    /** How much of the display the window's default size takes, as the device chose, or null for the shell's own. */
    public readonly sizeShare: number | null;

    /**
     * Whether the window is remembered where the person left it on each
     * display, as the device chose, or null for the shell's own.
     */
    public readonly remembersPlacement: boolean | null;

    /** The request as the shell keeps it. */
    public get text(): string {
        return JSON.stringify({
            workspaceId: this.workspaceId,
            windowId: this.windowId,
            spaceId: this.spaceId,
            isPrivate: this.isPrivate,
            pageId: this.pageId,
            input: this.input,
            ...(this.sizeShare === null ? {} : { sizeShare: this.sizeShare }),
            ...(this.remembersPlacement === null ? {} : { remembersPlacement: this.remembersPlacement }),
        });
    }

    // #endregion

    // #region Constructors

    public constructor(fields: {
        readonly workspaceId: string;
        readonly windowId: string | null;
        readonly spaceId: string;
        readonly isPrivate: boolean;
        readonly pageId: string | null;
        readonly input: string | null;
        readonly sizeShare?: number | null;
        readonly remembersPlacement?: boolean | null;
    }) {
        this.workspaceId = fields.workspaceId;
        this.windowId = fields.windowId;
        this.spaceId = fields.spaceId;
        this.isPrivate = fields.isPrivate;
        this.pageId = fields.pageId;
        this.input = fields.input;
        this.sizeShare = fields.sizeShare ?? null;
        this.remembersPlacement = fields.remembersPlacement ?? null;
    }

    // #endregion

    // #region Actions - Wire

    /** The request `text` describes, or null for anything else. */
    public static read(text: string | null): QuickWindowRequest | null {
        if (!text) return null;
        let parsed: unknown;
        try {
            parsed = JSON.parse(text);
        } catch {
            return null;
        }
        if (parsed === null || typeof parsed !== "object") return null;
        const payload = parsed as QuickWindowRequestPayload;
        const { workspaceId, windowId, spaceId } = payload;
        if (typeof workspaceId !== "string" || typeof spaceId !== "string") return null;
        if (windowId !== null && typeof windowId !== "string") return null;
        return new QuickWindowRequest({
            workspaceId,
            windowId,
            spaceId,
            isPrivate: payload.isPrivate === true,
            pageId: typeof payload.pageId === "string" ? payload.pageId : null,
            input: typeof payload.input === "string" ? payload.input : null,
            sizeShare: typeof payload.sizeShare === "number" && payload.sizeShare > 0 ? payload.sizeShare : null,
            remembersPlacement: typeof payload.remembersPlacement === "boolean" ? payload.remembersPlacement : null,
        });
    }

    // #endregion

    // #region Actions - Placement

    /**
     * What the shell needs to place the window, as the device's own preferences say:
     * how much of its display the window's default size takes,
     * and whether it is remembered where the person left it.
     * A null field asks the shell for its own.
     */
    public static placement(state: CoreState): {
        readonly sizeShare: number | null;
        readonly remembersPlacement: boolean | null;
    } {
        return {
            sizeShare: state.appearance?.quickWindowSize ?? null,
            remembersPlacement: state.links?.remembersQuickWindowPlacement ?? null,
        };
    }

    // #endregion

    // #region Actions - Opening

    /**
     * Opens a Quick Window for this request over the window `shell` speaks
     * for, or, for a link another app handed Crest (`fromApp`), over the
     * window the person was in there, as the Mac's `openQuickWindow`. Answers
     * whether it opened.
     */
    public async open(shell: ShellTransport, fromApp = false): Promise<boolean> {
        SpaceInactivityLock.expectWindow();
        let hasOpened = false;
        try {
            hasOpened = (await shell.openQuickWindow(this.text, fromApp)) !== null;
        } finally {
            if (!hasOpened) SpaceInactivityLock.stopExpectingWindow();
        }
        return hasOpened;
    }

    /** An empty Quick Window in the same Space, beside the same browser window, as the Mac's `.empty`. */
    public emptied(spaceId: string): QuickWindowRequest {
        return new QuickWindowRequest({
            ...this,
            spaceId,
            pageId: null,
            input: null,
            sizeShare: null,
            remembersPlacement: null,
        });
    }

    /**
     * This request with the placement fields the device's preferences say
     * now, as the shell reads them when it opens the window: how much of the
     * display its default size takes, and whether it remembers where the
     * person left it. The fields a request already holds may be stale, since
     * an opened window keeps the request it opened with.
     */
    public placed(state: CoreState): QuickWindowRequest {
        return new QuickWindowRequest({ ...this, ...QuickWindowRequest.placement(state) });
    }

    // #endregion
}
