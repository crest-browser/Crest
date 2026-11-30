import type { PageState, SpaceState, TabState, WindowState } from "@crest/contracts";

import type { Session } from "../Session";
import { coreState } from "../use-core";

/**
 * What a window shows now, as the core's window state says: the Space, the
 * tab it shows there, and that tab's live page. The window's commands, its
 * palette, its sidebar and its Peek all speak for what it shows.
 */
export class WindowContents {
    // #region Variables

    private readonly session: Session;

    /** The window as the core keeps it. */
    public readonly window: WindowState | undefined = $derived.by(() =>
        coreState(this.session).windows.get(this.session.windowId),
    );

    /** The Space the window shows. */
    public readonly space: SpaceState | undefined = $derived.by(() =>
        this.window
            ? coreState(this.session).workspaces.get(this.session.workspaceId)?.spaces.get(this.window.shownSpaceId)
            : undefined,
    );

    /** The tab the window shows in its Space, or null. */
    public readonly tabId: string | null = $derived(
        this.window?.shownTabs.find((shown) => shown.spaceId === this.window?.shownSpaceId)?.tabId ?? null,
    );

    public readonly tab: TabState | undefined = $derived(
        this.space?.tabs.find((candidate) => candidate.id === this.tabId),
    );

    /** The live page of the tab the window shows, or null while it has none. */
    public readonly page: PageState | null = $derived.by(() => this.pageOf(this.tabId));

    private entries = $state(0);

    /**
     * How many times the window has finished entering a Space or keeping a
     * Peek as a tab, after which each card asks again whether it opens its page.
     */
    public get entryCount(): number {
        return this.entries;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion

    // #region Actions - Entering

    /** The window finished entering a Space, or keeping a Peek as a tab. */
    public entered(): void {
        this.entries += 1;
    }

    // #endregion

    // #region Actions - Pages

    /** The live page tab `tabId` holds in the window's workspace, or null. */
    public pageOf(tabId: string | null): PageState | null {
        if (tabId === null) return null;
        for (const page of coreState(this.session).pages.values()) {
            if (page.tabId === tabId && page.phase.holdsEnginePage) return page;
        }
        return null;
    }

    // #endregion
}
