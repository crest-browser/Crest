import { type CommandContext, type CommandPageFacts, InterfaceLayoutDirection } from "@crest/contracts";

import type { Session } from "../Session";
import type { UtilityPresentation } from "../utilities/UtilityPresentation.svelte";
import type { PageZoom } from "./PageZoom.svelte";
import type { WindowReaderMode } from "./ReaderMode/WindowReaderMode.svelte";
import type { WindowSidebar } from "./Sidebar/WindowSidebar.svelte";
import type { WindowContents } from "./WindowContents.svelte";
import type { WindowFindPages } from "./WindowFindPages.svelte";
import type { WindowPeek } from "./WindowPeek.svelte";
import { WindowRegionFocus } from "./WindowRegionFocus";

/**
 * What the core asks of a window with each command, Site Controls action or
 * menu choice it runs there (`CommandContext`): the window; the page the
 * command acts on, a Peek's while one shows over the tab, as the Mac's
 * `commandPage`; the facts about that page only the window knows; which way
 * the window reads; and the revision of its sidebar selection.
 */
export class WindowCommandContext {
    // #region Variables

    private readonly session: Session;
    private readonly contents: WindowContents;
    private readonly peek: WindowPeek;
    private readonly sidebar: WindowSidebar;
    private readonly utilities: UtilityPresentation;
    private readonly finds: WindowFindPages;
    private readonly zoom: PageZoom;
    private readonly reader: WindowReaderMode;

    /** Which way the window reads, as its document's direction says. */
    private get layoutDirection(): InterfaceLayoutDirection {
        return document.documentElement.matches(":dir(rtl)")
            ? InterfaceLayoutDirection.rightToLeft
            : InterfaceLayoutDirection.leftToRight;
    }

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        contents: WindowContents,
        peek: WindowPeek,
        sidebar: WindowSidebar,
        utilities: UtilityPresentation,
        finds: WindowFindPages,
        zoom: PageZoom,
        reader: WindowReaderMode,
    ) {
        this.session = session;
        this.contents = contents;
        this.peek = peek;
        this.sidebar = sidebar;
        this.utilities = utilities;
        this.finds = finds;
        this.zoom = zoom;
        this.reader = reader;
    }

    // #endregion

    // #region Actions - Context

    /** The context of a command run in the window now. */
    public current(): CommandContext {
        // Reader acts on the shown tab, even when a Peek receives other page commands.
        const shownPageId = this.contents.page?.id ?? null;
        return this.contextFor(this.peek.commandPageId ?? shownPageId, shownPageId);
    }

    /** The context for a control bound to a specific page. */
    public forPage(pageId: string): CommandContext {
        return this.contextFor(pageId, pageId);
    }

    private contextFor(pageId: string | null, readerPageId: string | null): CommandContext {
        return {
            windowId: this.session.windowId,
            pageId,
            layoutDirection: this.layoutDirection,
            pageFacts: this.facts(pageId, readerPageId),
            selectionRevision: this.sidebar.selection.revision,
        };
    }

    /** Cycles focus through this window's live regions. */
    public focusRegion(backwards: boolean): void {
        void WindowRegionFocus.move(this.sidebar, backwards);
    }

    /** Shows the new Space in an undocked sidebar after a keyboard switch. */
    public revealSidebarForSpaceShortcut(): void {
        this.sidebar.revealForSpaceShortcut();
    }

    /**
     * What only the window knows of the page `pageId` and of itself. Windows
     * has no developer toolbar, Home Screen or collapsing toolbar, so
     * those facts are always false; the page's engine can capture it, so the
     * core may ask, and the window says it has not built capture yet.
     */
    private facts(pageId: string | null, readerPageId: string | null): CommandPageFacts {
        const page = pageId ? this.session.core.state.pages.get(pageId) : undefined;
        const hasDocument = !!page && page.live.url !== null;
        const reader = this.reader.state(readerPageId);
        return {
            hasDocument,
            currentZoom: pageId ? this.zoom.factor(pageId) : null,
            canToggleReaderMode: reader.canToggle,
            isReaderModeActive: reader.isActive,
            canFindAgain: pageId !== null && this.finds.canFindAgain(pageId),
            canSearchUtility: this.utilities.hasSearch,
            hasDeveloperViewport: false,
            isDeveloperModeEnabled: false,
            canCapture: hasDocument,
            canOpenNextExtension: this.hasExtensions(),
            canAddToHomeScreen: false,
            canHideToolbar: false,
        };
    }

    /** Whether the shown Space's profile has extensions whose popups the next-extension command steps through. */
    private hasExtensions(): boolean {
        const profileId = this.contents.space?.profileId;
        return !!profileId && (this.session.core.state.installedExtensions.get(profileId)?.length ?? 0) > 0;
    }

    // #endregion
}
