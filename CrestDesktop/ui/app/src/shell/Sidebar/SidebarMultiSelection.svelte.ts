import { noSelection, type SidebarSelection } from "../sidebar-selection";

/**
 * The window's sidebar selection, as the Mac's `BrowserTabMultiSelection`
 * keeps it beside the shown tab; the core never stores it. Every change but
 * the outline's own keeping advances its revision, which a command or a menu
 * choice carries to the core, so a reselection the core asks for once an
 * action is done is dropped when the person changed the selection meanwhile.
 */
export class SidebarMultiSelection {
    // #region Variables

    private selection = $state.raw<SidebarSelection>(noSelection);
    private changes = 0;

    /** What the selection holds now. */
    public get current(): SidebarSelection {
        return this.selection;
    }

    /** How many times the selection has been changed, which a command's context carries. */
    public get revision(): number {
        return this.changes;
    }

    // #endregion

    // #region Actions - Selecting

    /** Replaces the selection, as the person's clicks and keys and the window's actions do. */
    public select(next: SidebarSelection): void {
        this.selection = next;
        this.changes += 1;
    }

    /** Keeps only what the sidebar still shows, which is no change of the person's, so the revision stays. */
    public keep(next: SidebarSelection): void {
        this.selection = next;
    }

    /** Lets the selection go, unless it changed since revision `expected` was taken. */
    public clear(expected: number | null): void {
        if (this.changedSince(expected)) return;
        this.select(noSelection);
    }

    /** Whether the selection changed since revision `expected` was taken; no revision asks nothing. */
    public changedSince(expected: number | null): boolean {
        return expected !== null && expected !== this.changes;
    }

    // #endregion
}
