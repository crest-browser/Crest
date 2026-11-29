import { type MenuIcon as CoreMenuIcon, MenuSeparatorRow, SpaceCrestMenuIcon, SymbolMenuIcon } from "@crest/contracts";

import type { MenuAction, MenuGroup, MenuIcon } from "../../menus";
import { InertLine } from "./InertLine";
import MenuActionRowView from "./MenuActionRowView.svelte";
import { MenuEntryLine } from "./MenuEntryLine";
import type { MenuLine } from "./MenuLine";
import MenuSeparatorRowView from "./MenuSeparatorRowView.svelte";
import MenuSubmenuRowView from "./MenuSubmenuRowView.svelte";
import MenuToggleRowView from "./MenuToggleRowView.svelte";
import { MenuView } from "./MenuView";
import { SubmenuLine } from "./SubmenuLine";

/**
 * Makes the entries of a menu the interface still builds itself
 * (`showContextMenu`) into lines of the window's menu layer, drawn by the
 * same components as a core menu's rows, so the two look and behave alike.
 */
export class MenuEntryLines {
    // #region Static Variables

    /** The entries' lines, which keep nothing of their own. */
    public static readonly shared = new MenuEntryLines();

    // #endregion

    // #region Actions - Entries

    /** The line of an action: a toggle's, when the action says whether it is on, else a plain row's. */
    public action(action: MenuAction): MenuLine {
        const face = {
            title: action.title,
            icon: this.icon(action.icon),
            isEnabled: action.enabled ?? true,
            keys: action.keys ?? null,
        };
        if (action.checked === undefined)
            return new MenuEntryLine(MenuView.row(MenuActionRowView, { row: face }), action, false);
        const row = { ...face, isChecked: action.checked };
        return new MenuEntryLine(MenuView.row(MenuToggleRowView, { row }), action, true);
    }

    /** The line of a submenu whose entries make `lines`, or none for a submenu with nothing in it. */
    public submenu(group: MenuGroup, lines: readonly MenuLine[]): MenuLine | null {
        if (lines.length === 0) return null;
        const row = { title: group.title, icon: this.icon(group.icon), isEnabled: group.enabled ?? true };
        return new SubmenuLine(MenuView.row(MenuSubmenuRowView, { row }), group.title, row.isEnabled, lines);
    }

    public separator(): MenuLine {
        return new InertLine(MenuView.row(MenuSeparatorRowView, { row: MenuSeparatorRow() }), "");
    }

    /** An entry's icon as a core menu's row carries it: a symbol, or a Space's crest. */
    private icon(icon: MenuIcon): CoreMenuIcon {
        return typeof icon === "string" ? SymbolMenuIcon({ symbol: icon }) : SpaceCrestMenuIcon(icon.space);
    }

    // #endregion
}
