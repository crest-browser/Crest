import { type BrowserCommand, type KeyCap, SettingsLabel, TextFormat, TextJoinStyle } from "@crest/contracts";

import { ShortcutQuestion } from "./ShortcutQuestion";
import type { ShortcutRequest } from "./ShortcutRequest";
import type { ShortcutsModel } from "./ShortcutsModel.svelte";

/** Other commands hold the keys, so the person chooses whether to take them, as the Mac's `BrowserShortcutInUse`. */
export class KeysInUseQuestion extends ShortcutQuestion {
    // #region Variables

    public get answerTitle(): SettingsLabel {
        return SettingsLabel.replaceKeys;
    }

    // #endregion

    // #region Constructors

    public constructor(request: ShortcutRequest, caps: readonly KeyCap[], holders: readonly BrowserCommand[]) {
        const names = KeysInUseQuestion.names(holders);
        super(request, caps, TextFormat.shared.format(SettingsLabel.usedBy.text, [names]));
    }

    // #endregion

    // #region Actions - Answering

    public answer(model: ShortcutsModel): void {
        void model.send(this.request, true);
    }

    /** The holders by name, all the numbers of one row as that row. */
    private static names(holders: readonly BrowserCommand[]): string {
        const titles = holders.map(({ title, selects }) => {
            const isRow = selects && holders.filter((holder) => holder.selects === selects).length > 1;
            return isRow ? selects.title : title;
        });
        return TextFormat.shared.join(TextJoinStyle.conjunction, [...new Set(titles)]);
    }

    // #endregion
}
