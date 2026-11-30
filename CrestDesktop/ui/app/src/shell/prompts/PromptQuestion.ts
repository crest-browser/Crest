import type { PromptDisplay, RoutedPrompt } from "@crest/contracts";

import { ChoiceQuestion } from "../questions/ChoiceQuestion";
import { PromptButton } from "./PromptButton";
import type { SheetFields } from "./SheetFields";
import type { WindowPrompts } from "./WindowPrompts.svelte";

/**
 * A prompt the core lists for the window that its question sheet asks, as
 * the core describes it (`PromptDisplay`): its heading, paragraphs, warning
 * and buttons, each kind adding the fields it takes. Its key is the prompt,
 * so the sheet and what the person typed stay while the core words it again.
 */
export abstract class PromptQuestion extends ChoiceQuestion {
    // #region Variables

    public readonly key: string;
    public readonly title: string;
    public readonly paragraphs: readonly string[];
    public readonly warns: boolean;
    public readonly buttons: readonly PromptButton[];
    public readonly elementId: string;

    /** The prompt's fields on the sheet, which every button reads from at the moment it is pressed. */
    protected readonly form: SheetFields;

    // #endregion

    // #region Constructors

    /**
     * The question `routed` asks, described as `display`, whose fields
     * `form` holds. The core lists the buttons in the order the Mac's alert
     * is built, whose first button, the default, stands at the trailing
     * edge (`BrowserDialogPresenter.swift:46-47,64-65,203-204`), so the
     * sheet, which lays its buttons out from the leading edge, takes them
     * from the last.
     */
    protected constructor(prompts: WindowPrompts, routed: RoutedPrompt, display: PromptDisplay, form: SheetFields) {
        super();
        this.key = routed.promptId;
        this.title = display.title;
        this.paragraphs = display.paragraphs;
        this.warns = display.warns;
        this.form = form;
        this.buttons = display.actions
            .map((action) => new PromptButton(prompts, routed.promptId, action, form))
            .reverse();
        this.elementId = `crest-prompt-${routed.promptId}`;
    }

    // #endregion
}
