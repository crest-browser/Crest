import type { Attachment } from "svelte/attachments";

import type { BrowserCommand, FixedShortcut, KeyCap } from "@crest/contracts";

import { CommandKeys, type ShownKeys } from "./CommandKeys.svelte";
import { TooltipPresenter } from "./TooltipPresenter.svelte";

// #region Types

/** What a tooltip says, as the Mac's `CrestTooltip`. */
export interface Tooltip {
    readonly title: string;
    /** The line under the title, such as why the control is off now, or null for a tooltip of one line. */
    readonly reason: string | null;
    readonly caps: readonly KeyCap[];
}

/** What a control does, which its tooltip names with the keys that do the same. */
export interface CommandTip {
    readonly command?: BrowserCommand | null;
    /** The keys Windows keeps for it, where it is no command. */
    readonly fixed?: FixedShortcut;
    /** What the control calls itself, or the command's own title. */
    readonly title?: string;
    readonly reason?: string | null;
    /** Whether the keys do now what the control does, to what it does it to; the tooltip shows none otherwise. */
    readonly showsKeys?: boolean;
}

// #endregion

/**
 * Says what a control does as the pointer rests on it, with the keys the
 * person runs it by, as the Mac's `commandHelp` does:
 * `<button {@attach CommandTooltip.of(() => ({ command: BrowserCommand.back }))}>`.
 * It takes the place of `title`, so a control never wears both. Assistive
 * technology hears the keys as the control's `aria-keyshortcuts`.
 */
export class CommandTooltip {
    // #region Variables

    private readonly describe: () => CommandTip | null;

    // #endregion

    // #region Constructors

    private constructor(describe: () => CommandTip | null) {
        this.describe = describe;
    }

    // #endregion

    // #region Actions - Attaching

    /** The tooltip of the control `describe` reads as it is now, or none while it answers null. */
    public static of(describe: () => CommandTip | null): Attachment {
        const tooltip = new CommandTooltip(describe);
        return (element) => tooltip.attach(element);
    }

    private attach(element: Element): () => void {
        $effect(() => {
            const announced = this.keysOf(this.describe()).announced;
            if (announced) element.setAttribute("aria-keyshortcuts", announced);
            else element.removeAttribute("aria-keyshortcuts");
        });
        return TooltipPresenter.shared.watch(element, () => this.read());
    }

    // #endregion

    // #region Actions - Reading

    private read(): Tooltip | null {
        const tip = this.describe();
        if (!tip) return null;
        const title = tip.title ?? tip.command?.title ?? tip.fixed?.title;
        return title ? { title, reason: tip.reason ?? null, caps: this.keysOf(tip).caps } : null;
    }

    private keysOf(tip: CommandTip | null): ShownKeys {
        if (!tip || tip.showsKeys === false) return CommandKeys.none;
        return tip.fixed ? CommandKeys.shared.ofFixed(tip.fixed) : CommandKeys.shared.of(tip.command ?? null);
    }

    // #endregion
}
