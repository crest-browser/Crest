import type { MenuAction } from "../../menus";
import { MenuLine } from "./MenuLine";
import type { MenuView } from "./MenuView";

/**
 * A row of a menu the interface still builds itself (`showContextMenu`),
 * drawn and handled as a core menu's row is, which runs its own action once
 * the menu has gone.
 */
export class MenuEntryLine extends MenuLine {
    // #region Variables

    private readonly action: MenuAction;

    // #endregion

    // #region Constructors

    public constructor(view: MenuView, action: MenuAction, showsCheck: boolean) {
        super(view, action.title, action.enabled ?? true, showsCheck);
        this.action = action;
    }

    // #endregion

    // #region Actions - Choosing

    public perform(): void {
        this.action.run();
    }

    // #endregion
}
