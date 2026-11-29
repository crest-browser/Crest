import type { MenuChoice } from "@crest/contracts";

import type { CoreMenuPresenter } from "./CoreMenuPresenter";
import { MenuLine } from "./MenuLine";
import type { MenuView } from "./MenuView";

/**
 * A row of a menu the core answered that the person can choose: choosing it
 * hands its choice back to the presenter that asked, which tells the core.
 * What the choice does is the core's to know.
 */
export class CoreChoiceLine extends MenuLine {
    // #region Variables

    private readonly presenter: CoreMenuPresenter;
    private readonly choice: MenuChoice;

    // #endregion

    // #region Constructors

    public constructor(
        view: MenuView,
        title: string,
        isEnabled: boolean,
        showsCheck: boolean,
        presenter: CoreMenuPresenter,
        choice: MenuChoice,
    ) {
        super(view, title, isEnabled, showsCheck);
        this.presenter = presenter;
        this.choice = choice;
    }

    // #endregion

    // #region Actions - Choosing

    public perform(): void {
        this.presenter.choose(this.choice);
    }

    // #endregion
}
