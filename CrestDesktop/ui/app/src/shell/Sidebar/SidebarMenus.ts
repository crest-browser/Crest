import {
    FolderContextMenu,
    SelectionContextMenu,
    type SelectionMenuAction,
    SelectionMenuChoice,
    SidebarBackgroundMenu,
    SpaceHeaderMenu,
    SplitGroupContextMenu,
    SplitGroupMenuAction,
    SplitGroupMenuChoice,
    TabContextMenu,
} from "@crest/contracts";

import type { Session } from "../../boot";
import { CoreMenuPresenter, type MenuQuestion } from "../ContextMenu/CoreMenuPresenter";
import { MenuLayer } from "../ContextMenu/MenuLayer.svelte";
import {
    folderItem,
    holds,
    itemParts,
    noSelection,
    pickedWith,
    preview,
    reconciled,
    type SelectionItem,
    tabItem,
    unitsShown,
} from "../sidebar-selection";
import { SidebarCommandContext } from "./SidebarCommandContext";
import type { WindowSidebar } from "./WindowSidebar.svelte";

/**
 * The sidebar's menus, each the core's answer to the question this asks, as
 * the Mac's sidebar shows its rows' menus: a tab's, a folder's, a split's,
 * the Space header's actions and the empty area's. A row the engaged
 * selection holds offers the selection's menu instead of its own, as the
 * Mac's right click does; a row it does not hold lets the selection go and
 * offers its own. This is the one place that choice is made.
 */
export class SidebarMenus {
    // #region Variables

    private readonly session: Session;
    private readonly sidebar: WindowSidebar;
    private readonly presenter: CoreMenuPresenter;

    // #endregion

    // #region Constructors

    public constructor(session: Session, sidebar: WindowSidebar, presenter: CoreMenuPresenter) {
        this.session = session;
        this.sidebar = sidebar;
        this.presenter = presenter;
    }

    // #endregion

    // #region Actions - Making

    /**
     * The menus of a sidebar that stands in no browser window, as Getting
     * Started's practice does: it asks under its own window, with its own
     * selection's revision.
     */
    public static standalone(session: Session, sidebar: WindowSidebar): SidebarMenus {
        const context = new SidebarCommandContext(session, sidebar);
        return new SidebarMenus(session, sidebar, new CoreMenuPresenter(session, context, MenuLayer.shared));
    }

    // #endregion

    // #region Actions - Rows

    /** The menu of a tab's row or pinned tile, right-clicked. */
    public tab(event: MouseEvent, spaceId: string, tabId: string): void {
        const { workspaceId, windowId } = this.session;
        const layoutDirection = this.presenter.layoutDirection;
        this.row(
            event,
            spaceId,
            tabItem(tabId),
            TabContextMenu({ workspaceId, windowId, spaceId, tabId, layoutDirection, isShared: false }),
        );
    }

    /** The menu of a folder's or group's header, right-clicked. */
    public folder(event: MouseEvent, spaceId: string, folderId: string): void {
        const { workspaceId, windowId } = this.session;
        this.row(event, spaceId, folderItem(folderId), FolderContextMenu({ workspaceId, windowId, spaceId, folderId }));
    }

    /**
     * The menu of a split's header, right-clicked, whose first member stands
     * for the split in the selection.
     */
    public splitGroup(event: MouseEvent, spaceId: string, groupId: string, firstMemberId: string): void {
        const { workspaceId, windowId } = this.session;
        const question = SplitGroupContextMenu({ workspaceId, windowId, spaceId, groupId });
        this.row(event, spaceId, tabItem(firstMemberId), question);
    }

    /** The split's own menu, from the button at the end of its header. */
    public splitGroupActions(anchor: Element, spaceId: string, groupId: string): void {
        const { workspaceId, windowId } = this.session;
        this.presenter.openBelow(anchor, SplitGroupContextMenu({ workspaceId, windowId, spaceId, groupId }));
    }

    /** The Space header's actions, from the button beside its name. */
    public spaceActions(anchor: Element, spaceId: string): void {
        const { workspaceId, windowId } = this.session;
        this.presenter.openBelow(
            anchor,
            SpaceHeaderMenu({ workspaceId, windowId, spaceId, tidyIsReady: false, canTidy: false }),
        );
    }

    /** The menu of the sidebar's empty area, right-clicked on the area itself rather than a row in it. */
    public background(event: MouseEvent, spaceId: string): void {
        if (event.target !== event.currentTarget) return;
        const { workspaceId, windowId } = this.session;
        this.presenter.openAt(event, SidebarBackgroundMenu({ workspaceId, windowId, spaceId }));
    }

    /**
     * Offers `own`, the menu of the row `item` names, or the selection's
     * menu when the engaged selection holds the row; a selection that does
     * not hold it goes.
     */
    private row(event: MouseEvent, spaceId: string, item: SelectionItem, own: MenuQuestion): void {
        const units = unitsShown(this.sidebar.element);
        const current = reconciled(this.sidebar.selection.current, units);
        const kept = holds(current, item) ? current : noSelection;
        this.sidebar.selection.select(kept);
        const picked = pickedWith(kept, item, units);
        this.presenter.openAt(event, picked ? this.selectionQuestion(spaceId, picked) : own);
    }

    /** The selection's menu, over the tabs and folders `picked` names. */
    private selectionQuestion(spaceId: string, picked: readonly SelectionItem[]): MenuQuestion {
        const named = picked.map((item) => ({ item, id: itemParts(item).id }));
        const { workspaceId, windowId } = this.session;
        return SelectionContextMenu({
            workspaceId,
            windowId,
            spaceId,
            tabIds: named.filter(({ item, id }) => item === tabItem(id)).map(({ id }) => id),
            folderIds: named.filter(({ item, id }) => item === folderItem(id)).map(({ id }) => id),
        });
    }

    // #endregion

    // #region Actions - Gestures

    /**
     * Does what the selection menu's row `action` does to `picked`, as the
     * selection's keys do on the Mac: Ctrl+C copies, Ctrl+D duplicates,
     * Ctrl+Backspace deletes and Ctrl+W archives the picks. The picks belong
     * to the Space they were made in; one the window left meanwhile lets them go.
     */
    public async actOnSelection(picked: readonly SelectionItem[], action: SelectionMenuAction): Promise<void> {
        const spaceId = this.sidebar.spaceId;
        if (!spaceId) return;
        const picks = await preview(this.session, spaceId, picked);
        if (this.sidebar.spaceId !== spaceId) return;
        const { workspaceId } = this.session;
        this.presenter.choose(SelectionMenuChoice({ workspaceId, spaceId, selection: picks.selection, action }));
    }

    /** A middle click on a split's header closes it, as its menu's Close Split does, where the menu offers it. */
    public closeSplit(event: MouseEvent, spaceId: string, groupId: string): void {
        if (event.button !== 1) return;
        const { workspaceId } = this.session;
        this.presenter.choose(
            SplitGroupMenuChoice({ workspaceId, spaceId, groupId, action: SplitGroupMenuAction.closeSplit }),
        );
    }

    // #endregion
}
