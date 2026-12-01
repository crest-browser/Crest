<script lang="ts">
    import type { Snippet } from "svelte";

    import { motion as tokens } from "@crest/design";

    import { Presence } from "../../../animation/Presence";
    import { SheetModel } from "./SheetModel.svelte";

    /**
     * A dialog as the Mac's alert sheet draws one: its question above, its
     * buttons below, the second before the primary one, as Cancel stands
     * before OK. Enter answers with the primary button, and Escape as
     * `onEscape` says, which is the second button unless that would go ahead
     * with something the person should choose.
     *
     * It comes in as it is drawn and goes with the block that holds it, so a
     * view puts it straight in the block that shows it, as a backdrop's.
     */
    let {
        title,
        primary,
        secondary,
        warning = false,
        destructive = false,
        onPrimary,
        onSecondary,
        onEscape,
        children,
    }: {
        title: string;
        primary: string;
        secondary?: string;
        warning?: boolean;
        /** The primary button deletes or clears, which the Mac's alert draws in red on a tint of it. */
        destructive?: boolean;
        onPrimary: () => void;
        onSecondary?: () => void;
        onEscape: () => void;
        children?: Snippet;
    } = $props();

    const sheet = new SheetModel({
        get onPrimary() {
            return onPrimary;
        },
        get onSecondary() {
            return onSecondary;
        },
        get onEscape() {
            return onEscape;
        },
    });
</script>

<div
    class={["sheet", warning && "warning", sheet.wraps && "wraps"]}
    role="alertdialog"
    aria-modal="true"
    aria-label={title}
    in:Presence.transition|global={{ pose: { opacity: 0, scale: 1.04 }, timing: tokens.floatingPane }}
    out:Presence.transition={{ pose: { opacity: 0, scale: 0.98 }, timing: tokens.floatingPane }}
>
    <!-- svelte-ignore a11y_no_noninteractive_element_interactions -->
    <form
        tabindex="-1"
        onsubmit={(event) => sheet.submit(event)}
        onkeydown={(event) => sheet.press(event)}
        {@attach sheet.hold()}
    >
        <div class="sheet-body" {@attach sheet.measure()}>
            <h2 class="sheet-title">{title}</h2>
            {@render children?.()}
        </div>
        <div class="sheet-actions">
            {#if secondary}<button type="button" class="sheet-button" onclick={() => sheet.second()}>
                    {secondary}
                </button>{/if}
            <button type="submit" class={["sheet-button primary", destructive && "destructive"]}>{primary}</button>
        </div>
    </form>
</div>
