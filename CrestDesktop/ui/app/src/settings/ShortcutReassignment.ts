import { type KeyCombination, ReassignShortcut, type ShortcutCommand } from "@crest/contracts";

import type { Session } from "../boot";
import { ShortcutKeys } from "../core/ShortcutKeys";
import { IntentQuestion } from "../shell/questions/IntentQuestion";

/** Asks before keys another command holds move to `command`, as the Mac's shortcut recorder asks (`ShortcutInUse`). */
export class ShortcutReassignment extends IntentQuestion {
    // #region Constructors

    /** Asks whether `command` takes `keys` from `holders`, the commands that have them now. */
    public constructor(
        session: Session,
        command: ShortcutCommand,
        keys: KeyCombination,
        holders: readonly ShortcutCommand[],
    ) {
        super(
            session,
            {
                title: "Shortcut Already in Use",
                message:
                    `${new ShortcutKeys(keys).text} is assigned to ${holders.map((holder) => holder.title).join(", ")}. ` +
                    "Replacing it will clear the shortcut from that command.",
                confirmTitle: "Replace Existing Shortcut",
                isDestructive: false,
            },
            ReassignShortcut({ command, keys }),
        );
    }

    // #endregion
}
