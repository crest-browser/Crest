import type { AnchoredPermissionPrompt, RoutedPrompt } from "@crest/contracts";

import type { PermissionChoice } from "./PermissionChoice.svelte";
import { PromptButton } from "./PromptButton";
import type { WindowPrompts } from "./WindowPrompts.svelte";

/**
 * A site's permission request waiting in its page's Site Controls, as the
 * Mac's `SiteControlsWaitingItem` shows it (lines 45-67, 105-142): what the
 * site asks, with the core's symbol, the site and the site it asks from
 * inside, Deny and Allow in the core's order with their full names for
 * assistive technologies, and the switch that remembers the answer in the
 * Space. Neither button is the default and neither answers Escape, as the
 * core describes them, so no key pressed in the page grants it.
 */
export class WaitingPermission {
    // #region Variables

    /** The request, which the panel opens for once as it arrives. */
    public readonly promptId: string;
    public readonly title: string;
    /** The site, and the site it asks from inside where that is another, in reading order. */
    public readonly details: readonly string[];
    public readonly symbol: string;
    public readonly rememberLabel: string;
    public readonly buttons: readonly PromptButton[];
    /** Whether the answer is remembered in the Space, which the person may change before answering. */
    public readonly choice: PermissionChoice;

    // #endregion

    // #region Constructors

    /** The request `routed` asks, described as `surface`, remembered as `choice` says. */
    public constructor(
        prompts: WindowPrompts,
        routed: RoutedPrompt,
        surface: AnchoredPermissionPrompt,
        choice: PermissionChoice,
    ) {
        this.promptId = routed.promptId;
        this.title = surface.display.title;
        this.details = surface.display.paragraphs;
        this.symbol = surface.symbol;
        this.rememberLabel = surface.rememberLabel;
        this.choice = choice;
        this.buttons = surface.display.actions.map(
            (action) => new PromptButton(prompts, routed.promptId, action, choice),
        );
    }

    // #endregion
}
