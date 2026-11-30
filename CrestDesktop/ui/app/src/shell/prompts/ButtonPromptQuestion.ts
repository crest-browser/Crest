import type { ButtonPrompt, RoutedPrompt } from "@crest/contracts";

import type { QuestionDetail } from "../questions/QuestionDetail";
import { PromptQuestion } from "./PromptQuestion";
import type { SheetFields } from "./SheetFields";
import type { WindowPrompts } from "./WindowPrompts.svelte";

/**
 * A prompt answered by its buttons alone (`ButtonPrompt`): a script's alert
 * or confirmation, leaving a page, or a download to go on with or keep, as
 * the Mac's alerts ask them (`BrowserDialogPresenter.swift:26-69,375-441`).
 */
export class ButtonPromptQuestion extends PromptQuestion {
    // #region Variables

    public get fields(): QuestionDetail | null {
        return null;
    }

    // #endregion

    // #region Constructors

    public constructor(prompts: WindowPrompts, routed: RoutedPrompt, surface: ButtonPrompt, form: SheetFields) {
        super(prompts, routed, surface.display, form);
    }

    // #endregion
}
