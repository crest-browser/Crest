/**
 * Where a window that shows no tabs opens what its page's menu opens in a new
 * tab. The engine would put the tab in that window, which has no place for
 * it, so the window opens the address itself.
 */
export interface PageMenuTabs {
    /** Whether a tab can load `address`, or the menu leaves its row out. */
    canOpen(address: string): boolean;

    /** Opens `address` in a new tab. */
    open(address: string): void;
}
