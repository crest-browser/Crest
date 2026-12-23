import type { KeyCombination } from "@crest/contracts";

import { MenuLine } from "../../shell/ContextMenu/MenuLine";
import { MenuView } from "../../shell/ContextMenu/MenuView";
import ShortcutActionRowView from "./ShortcutActionRowView.svelte";

// #region Types

/** How an item of a shortcut row's menu looks. */
export interface ShortcutAction {
    readonly title: string;
    readonly symbol: string;
    readonly isEnabled?: boolean;
    /** Whether it is on, for one that shows whether it is. */
    readonly isOn?: boolean;
    /** Whether it is one of a set only one of which is on. */
    readonly isExclusive?: boolean;
    /** Whether it says which keys it has, or that it has none. */
    readonly showsKeys?: boolean;
    readonly keys?: KeyCombination | null;
}

// #endregion

/** One item of a shortcut row's menu, as the Mac's `BrowserShortcutMenuItem`. */
export class ShortcutActionLine extends MenuLine {
    // #region Variables

    private readonly run: () => void;

    // #endregion

    // #region Constructors

    public constructor(action: ShortcutAction, run: () => void) {
        const isOffered = action.isEnabled ?? true;
        super(MenuView.row(ShortcutActionRowView, { action }), action.title, isOffered, action.isOn !== undefined);
        this.run = run;
    }

    // #endregion

    // #region Actions - Choosing

    public perform(): void {
        this.run();
    }

    // #endregion
}
