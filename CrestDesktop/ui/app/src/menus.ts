import type { KeyCombination, SpaceBranding, SpaceState } from "@crest/contracts";

import { MenuEntryLines } from "./shell/ContextMenu/MenuEntryLines";
import { MenuLayer } from "./shell/ContextMenu/MenuLayer.svelte";
import type { MenuLine } from "./shell/ContextMenu/MenuLine";

/** Whether one of the interface's menus is open, which keeps a floating sidebar out. */
export function isMenuOpen(): boolean {
    return MenuLayer.shared.isOpen;
}

/**
 * What a menu item shows before its title, as every menu row on the Mac
 * does: an SF Symbol for an action, or a Space's own identity for a Space,
 * as Move to Space shows it.
 */
export type MenuIcon = string | { readonly space: { readonly symbol: string; readonly branding: SpaceBranding } };

/** A Space's row in a menu, under its crest, as the Mac's BrowserSpaceIdentityLabel. */
export function spaceMenuIcon(space: SpaceState): MenuIcon {
    return { space: { symbol: space.settings.symbol, branding: space.settings.look } };
}

/** One thing a menu offers: what it is called, whether it can act now, and what it does. */
export interface MenuAction {
    readonly title: string;
    readonly icon: MenuIcon;
    readonly run: () => void;
    readonly enabled?: boolean;
    readonly checked?: boolean;
    /** The keys the command it runs answers to, shown beside it. */
    readonly keys?: KeyCombination | null;
}

/** A submenu, such as Move to Space. */
export interface MenuGroup {
    readonly title: string;
    readonly icon: MenuIcon;
    readonly submenu: readonly MenuEntry[];
    readonly enabled?: boolean;
}

export type MenuEntry = MenuAction | MenuGroup | "separator";

/**
 * The lines that show `entries` on the window's menu layer: no separator at
 * either end or beside another, and no empty submenu.
 */
function linesOf(entries: readonly MenuEntry[]): MenuLine[] {
    const lines = MenuEntryLines.shared;
    const shown: MenuLine[] = [];
    let separated = false;
    for (const entry of entries) {
        if (entry === "separator") {
            separated = shown.length > 0;
            continue;
        }
        const line = "submenu" in entry ? lines.submenu(entry, linesOf(entry.submenu)) : lines.action(entry);
        if (!line) continue;
        if (separated) shown.push(lines.separator());
        separated = false;
        shown.push(line);
    }
    return shown;
}

/**
 * Shows `entries` as a menu where `event` happened, in the window, and does
 * what the person chose once the menu has gone. It draws on the same layer
 * as the menus the core answers.
 */
export function showContextMenu(
    event: { clientX: number; clientY: number },
    entries: readonly MenuEntry[],
): Promise<void> {
    return MenuLayer.shared.present({ clientX: event.clientX, clientY: event.clientY }, linesOf(entries));
}
