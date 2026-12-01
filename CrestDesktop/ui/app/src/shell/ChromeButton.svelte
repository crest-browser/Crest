<script lang="ts">
    import type { HTMLButtonAttributes } from "svelte/elements";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { ChromeButtonPress } from "./ChromeButtonPress";

    /** One of the window's small symbol buttons. */
    let {
        symbol,
        label,
        onClick,
        disabled = false,
        hasPopup,
        className,
        size = 16,
    }: {
        symbol: string;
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
    <SymbolIcon name={symbol} {size} />
</button>
