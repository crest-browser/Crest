import type { KeyCombination } from "@crest/contracts";

/** Lets a mounted sidebar claim the keys that brought a command from the shell. */
export class SidebarCommand extends Event {
    // #region Static Variables

    public static readonly eventName = "crest-sidebar-command";

    // #endregion

    // #region Variables

    public readonly keys: KeyCombination;

    // #endregion

    // #region Constructors

    public constructor(keys: KeyCombination) {
        super(SidebarCommand.eventName, { cancelable: true });
        this.keys = keys;
    }

    // #endregion
}
