<script lang="ts">
    import { Circle } from "@lucide/svelte";

    import { DrawnSymbol } from "./DrawnSymbols/DrawnSymbol";
    import { symbols } from "./symbols";

    /**
     * An SF Symbol by name, as the core's data names them: the icon mapped to
     * it, a symbol drawn to its own shape where an outline would read as
     * another symbol (`DrawnSymbol`), or the fallback for a name with no
     * counterpart yet.
     */
    let {
        name,
        size = 16,
        class: className = undefined,
        strokeWidth = 1.75,
    }: {
        name: string | null | undefined;
        size?: number;
        class?: string;
        strokeWidth?: number;
    } = $props();

    const drawn = $derived(DrawnSymbol.named(name));
    const Icon = $derived((name && symbols[name]) || Circle);
</script>

{#if drawn}
    <svg
        viewBox="0 0 12 12"
        aria-hidden="true"
        {...drawn.attributes}
        width={size}
        height={size}
        class={className}
        {@attach drawn.draw}
    ></svg>
{:else}
    <Icon {size} {strokeWidth} class={className} aria-hidden="true" />
{/if}
