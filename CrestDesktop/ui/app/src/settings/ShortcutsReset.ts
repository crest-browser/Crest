import { ResetShortcuts } from "@crest/contracts";

import type { Session } from "../boot";
import { IntentQuestion } from "../shell/questions/IntentQuestion";

/** Asks before every Crest command goes back to its default keys, as the Mac's Reset All… asks. */
export class ShortcutsReset extends IntentQuestion {
    // #region Constructors

    public constructor(session: Session) {
        super(
            session,
            {
                title: "Reset all Crest shortcuts?",
                message: "Every Crest command will return to its default shortcut.",
                confirmTitle: "Reset Crest Shortcuts",
                isDestructive: false,
            },
            ResetShortcuts(),
        );
    }

    // #endregion
}
