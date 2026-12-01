<script lang="ts">
    import type { Snippet } from "svelte";
    import type { HTMLButtonAttributes } from "svelte/elements";

    import { glyphs } from "@crest/design";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { ChromeButtonPress } from "./ChromeButtonPress";

    /** One of the window's small symbol buttons. */
    let {
        symbol,
        children,
        label,
        onClick,
        disabled = false,
        hasPopup,
        className,
        size = glyphs.toolbar.size,
    }: {
        symbol?: string;
        children?: Snippet;
        label: string;
        /** Hears the click with the button, for a menu that opens below it. */
        onClick?: (button: HTMLButtonElement) => void;
        disabled?: boolean;
        hasPopup?: HTMLButtonAttributes["aria-haspopup"];
        className?: string;
        /** The symbol's box. */
        size?: number;
    } = $props();

    const press = new ChromeButtonPress();
</script>

<button
    class={className ? `chrome-button ${className}` : "chrome-button"}
    aria-label={label}
    aria-haspopup={hasPopup}
    title={label}
    {disabled}
    onclick={(event) => onClick?.(event.currentTarget)}
    onpointerdown={(event) => press.pointerDown(event, disabled)}
    onkeydown={(event) => press.keyDown(event, disabled)}
    onkeyup={(event) => press.keyUp(event)}
    onfocusout={(event) => press.focusOut(event)}
>
    {#if children}
        {@render children()}
    {:else if symbol}
        <SymbolIcon name={symbol} {size} />
    {/if}
</button>
