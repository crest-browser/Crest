import { untrack } from "svelte";

import {
    type PageState,
    type SharedPinSidebar,
    SharedPinSidebars,
    type SpaceState,
    type TabState,
    type WindowState,
} from "@crest/contracts";

import type { Session } from "../Session";

// #region Types

interface SharedPinProjection {
    readonly space: SpaceState;
    readonly owner: SpaceState;
    readonly sidebar: SharedPinSidebar;
}

// #endregion

/**
 * What a window shows now, as the core's window state says: the Space, the
 * tab it shows there, and that tab's live page. The window's commands, its
 * palette, its sidebar and its Peek all speak for what it shows.
 */
export class WindowContents {
    // #region Variables

    private readonly session: Session;

    private readonly workspace = $derived.by(() => this.session.state.workspaces.get(this.session.workspaceId));
    private readonly listedSpaces = $derived(
        (this.workspace?.order ?? [])
            .map((id) => this.workspace?.spaces.get(id))
            .filter((space): space is SpaceState => !!space),
    );
    private sharedPins = $state.raw<ReadonlyMap<string, SharedPinProjection>>(new Map());

    /** The window's Spaces in sidebar order, with the core's shared pin outlines applied. */
    public readonly spaces = $derived(
        this.listedSpaces.map((space) => {
            const pins = this.sharedPins.get(space.id);
            const owner = space.pinOwnerId ? this.workspace?.spaces.get(space.pinOwnerId) : undefined;
            return pins &&
                space.tabs === pins.space.tabs &&
                space.sidebar === pins.space.sidebar &&
                owner?.id === pins.owner.id &&
                owner.tabs === pins.owner.tabs &&
                owner.sidebar === pins.owner.sidebar
                ? { ...space, tabs: pins.sidebar.tabs, sidebar: pins.sidebar.sidebar }
                : space;
        }),
    );

    /** The window as the core keeps it. */
    public readonly window: WindowState | undefined = $derived.by(() =>
        this.session.state.windows.get(this.session.windowId),
    );

    /** The Space the window shows. */
    public readonly space: SpaceState | undefined = $derived.by(() =>
        this.spaces.find((space) => space.id === this.window?.shownSpaceId),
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
        $effect(() => {
            const spaces = this.workspace?.spaces;
            if (spaces) return untrack(() => this.readSharedPins(spaces));
        });
    }

    // #endregion

    // #region Actions - Spaces

    private readSharedPins(spaces: ReadonlyMap<string, SpaceState>): (() => void) | undefined {
        if (![...spaces.values()].some((space) => space.pinOwnerId !== null)) {
            this.sharedPins = new Map();
            return;
        }
        let current = true;
        const { core, workspaceId } = this.session;
        void core.query(SharedPinSidebars({ workspaceId })).then(
            (sidebars) => {
                if (!current) return;
                this.sharedPins = new Map(
                    sidebars.flatMap((sidebar) => {
                        const space = spaces.get(sidebar.id);
                        const owner = space?.pinOwnerId ? spaces.get(space.pinOwnerId) : undefined;
                        return space && owner ? [[sidebar.id, { space, owner, sidebar }]] : [];
                    }),
                );
            },
            () => undefined,
        );
        return () => {
            current = false;
        };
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
        for (const page of this.session.state.pages.values()) {
            if (page.tabId === tabId && page.phase.holdsEnginePage) return page;
        }
        return null;
    }

    // #endregion
}
