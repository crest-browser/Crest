import type { DataRetention, SpaceState } from "@crest/contracts";

import { WindowQuestion } from "../shell/questions/WindowQuestion";
import type { RetentionCategory, RetentionChoices } from "./RetentionChoices";

/** Asks before a shorter time deletes a Space's older records at once, as the Mac's retention section does. */
export class RetentionShortening extends WindowQuestion {
    // #region Variables

    private readonly choices: RetentionChoices;
    private readonly space: SpaceState;
    private readonly category: RetentionCategory;
    private readonly proposed: DataRetention;

    // #endregion

    // #region Constructors

    public constructor(
        choices: RetentionChoices,
        space: SpaceState,
        category: RetentionCategory,
        proposed: DataRetention,
    ) {
        super({
            title: "Permanently delete older records?",
            message:
                `This immediately and permanently deletes ${category.records} older than ` +
                `${proposed.title.toLowerCase()} in this Space, including synced copies. ` +
                "Downloaded files stay on disk.",
            confirmTitle: `Use ${proposed.title}`,
            isDestructive: false,
        });
        this.choices = choices;
        this.space = space;
        this.category = category;
        this.proposed = proposed;
    }

    // #endregion

    // #region Actions - Answers

    public confirm(): void {
        this.choices.apply(this.space, this.category, this.proposed);
    }

    // #endregion
}
