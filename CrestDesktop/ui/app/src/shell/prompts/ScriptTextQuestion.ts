import type { RoutedPrompt, ScriptTextPrompt } from "@crest/contracts";

import { QuestionDetail } from "../questions/QuestionDetail";
import { PromptQuestion } from "./PromptQuestion";
import ScriptTextField from "./ScriptTextField.svelte";
import type { SheetFields } from "./SheetFields";
import type { WindowPrompts } from "./WindowPrompts.svelte";

/**
 * A script's question that takes text (`ScriptTextPrompt`), as the Mac's
 * `presentPrompt` asks it: one field under the page's message, starting with
 * what the page put in it (`BrowserDialogPresenter.swift:71-89`).
 */
export class ScriptTextQuestion extends PromptQuestion {
    // #region Variables

    private readonly defaultText: string;

    public get fields(): QuestionDetail {
        return QuestionDetail.of(ScriptTextField, {
            fields: this.form,
            defaultText: this.defaultText,
            labelledBy: this.fieldLabelId,
        });
    }

    // #endregion

    // #region Constructors

    public constructor(prompts: WindowPrompts, routed: RoutedPrompt, surface: ScriptTextPrompt, form: SheetFields) {
        super(prompts, routed, surface.display, form);
        this.defaultText = surface.defaultText;
    }

    // #endregion
}
