import {
    LoadAddress,
    MenuLabel,
    PagePhase,
    ReturnToSavedAddress,
    SidebarChromeLabel,
    TabPlacement,
    type TabState,
} from "@crest/contracts";

import { SpecialKey } from "../../core/SpecialKey";
import type { Session } from "../../Session";
import { SidebarLayout } from "../SidebarLayout";

/** Reactive state and handlers supplied to a sidebar tab row. */
export interface TabRowSource {
    readonly tab: TabState;
    readonly pageId: string | null;
    readonly resident: boolean;
    readonly renaming: boolean;
    activates(event: MouseEvent): boolean;
    select(event: MouseEvent | KeyboardEvent): void;
    close(): void;
    middleClick(): void;
}

/**
 * Presentation helpers and keyboard/mouse dispatch for one sidebar tab row.
 * Holds no reactive state or effects so 500-tab lists stay allocation-light.
 */
export class TabRowModel {
    // #region Static Variables

    /** The tab's icon in its row. */
    private static readonly iconSelector = ".tab-icon";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly source: TabRowSource;

    /** Whether the tab's page is resident or live in the engine. */
    public get loaded(): boolean {
        if (this.source.resident) return true;
        const id = this.source.pageId;
        return id !== null && this.session.state.pages.get(id)?.phase === PagePhase.live;
    }

    /** Whether the tab's page is currently loading. */
    public get loading(): boolean {
        const id = this.source.pageId;
        return id !== null && this.session.state.pages.get(id)?.live.isLoading === true;
    }

    /** The scaled icon size in CSS pixels for this row. */
    public get iconSize(): number {
        return SidebarLayout.rowIconSize * this.session.appearance.current.tabContentScale;
    }

    /** The rename field placeholder and accessible label. */
    public get renamePlaceholder(): string {
        return SidebarChromeLabel.tabName.text;
    }

    /** The close button's tooltip and accessible label. */
    public get closeLabel(): string {
        return MenuLabel.closeTab.text;
    }

    // #endregion

    // #region Constructors

    /** Creates the lightweight presentation helper for a tab row in `session`. */
    public constructor(session: Session, source: TabRowSource) {
        this.session = session;
        this.source = source;
    }

    // #endregion

    // #region Actions - Interaction

    /** A preview row is independent of the sidebar's roving focus. */
    public mountPreview(element: HTMLElement): void {
        element.tabIndex = 0;
    }

    /** Activates the tab on Return or Space when the row itself holds focus. */
    public keyDown(event: KeyboardEvent): void {
        if (this.source.renaming || event.target !== event.currentTarget) return;
        if (!SpecialKey.returnKey.matches(event) && !SpecialKey.space.matches(event)) return;
        event.preventDefault();
        this.source.select(event);
    }

    /**
     * A click on the row selects the tab, except a click on the icon of a
     * saved tab that wandered from its saved address where the person chose
     * so in Tabs settings, which returns it there, as the Mac's
     * `BrowserSidebarTabActivationButton.faviconPrimaryClick` does.
     */
    public click(event: MouseEvent): void {
        const onIcon = event.target instanceof Element && event.target.closest(TabRowModel.iconSelector) !== null;
        if (onIcon && this.source.activates(event) && this.returnsToSavedAddress()) return;
        this.source.select(event);
    }

    /** Returns the tab to its saved address when its icon does, answering whether it did. */
    private returnsToSavedAddress(): boolean {
        const { core, state, workspaceId } = this.session;
        const { tab, pageId } = this.source;
        const workspace = state.workspaces.get(workspaceId);
        const saved = tab.savedUrl;
        if (!workspace?.appPreferences.savedTabFaviconReturnsToSavedUrl || !saved) return false;
        if (tab.placement !== TabPlacement.saved || !tab.isAwayFromSavedAddress) return false;
        const space = [...workspace.spaces.values()].find((known) => known.tabs.some((other) => other.id === tab.id));
        if (!space) return false;
        void core
            .sendQuietly(ReturnToSavedAddress({ workspaceId, spaceId: space.id, tabId: tab.id }))
            .then((returned) => {
                const page = pageId ? state.pages.get(pageId) : undefined;
                if (returned && page && page.live.pendingUrl !== saved)
                    void core.sendQuietly(LoadAddress({ pageId: page.id, url: saved }));
            });
        return true;
    }

    /** Triggers middle-click handling when the auxiliary middle button is clicked. */
    public auxClick(event: MouseEvent): void {
        if (event.button === 1) this.source.middleClick();
    }

    /** Closes the tab without propagating the click to the row itself. */
    public closeClick(event: MouseEvent): void {
        event.stopPropagation();
        this.source.close();
    }

    // #endregion
}
