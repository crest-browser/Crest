import type { ExtensionConsentPrompt, FileDestinationPrompt, RoutedPrompt } from "@crest/contracts";

import { PromptPlacement } from "./PromptPlacement";
import type { PromptQuestion } from "./PromptQuestion";
import type { WaitingPermission } from "./WaitingPermission";
import type { WindowPrompts } from "./WindowPrompts.svelte";

// #region Types

/** A download's question where its file goes, which the shell's chooser answers. */
export interface DestinationQuestion {
    readonly routed: RoutedPrompt;
    readonly surface: FileDestinationPrompt;
}

/** An extension install's consent, which its review asks. */
export interface ConsentQuestion {
    readonly routed: RoutedPrompt;
    readonly surface: ExtensionConsentPrompt;
}

// #endregion

/**
 * Where each prompt the core lists for one window shows, oldest first, as
 * one answer of `WindowPromptQueue` places them: the questions the window's
 * sheet asks, one at a time in that order; each page's first permission
 * request, which waits in its Site Controls; the downloads whose file needs
 * a place; and the consents install reviews ask.
 */
export class PromptPlaces {
    // #region Variables

    /** Every prompt listed, by its id. */
    public readonly listed: ReadonlySet<string>;
    public readonly sheets: readonly PromptQuestion[];
    /** Each page's first waiting permission request, by page. */
    public readonly permissions: ReadonlyMap<string, WaitingPermission>;
    public readonly destinations: readonly DestinationQuestion[];
    /** Each install review's consent, by install. */
    public readonly consents: ReadonlyMap<string, ConsentQuestion>;

    // #endregion

    // #region Constructors

    /** Places `waiting`, the window's prompts oldest first, for the window's `prompts`. */
    public constructor(prompts: WindowPrompts, waiting: readonly RoutedPrompt[]) {
        const sheets: PromptQuestion[] = [];
        const permissions = new Map<string, WaitingPermission>();
        const destinations: DestinationQuestion[] = [];
        const consents = new Map<string, ConsentQuestion>();
        for (const routed of waiting)
            new PromptPlacement(prompts, routed, { sheets, permissions, destinations, consents });
        this.listed = new Set(waiting.map((routed) => routed.promptId));
        this.sheets = sheets;
        this.permissions = permissions;
        this.destinations = destinations;
        this.consents = consents;
    }

    // #endregion
}
