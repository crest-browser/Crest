<script lang="ts">
    import SymbolIcon from "../SymbolIcon.svelte";
    import type { UtilityRowProps } from "./UtilityRowView";

    /**
     * One history visit row in the sidebar's History list, drawing the core's
     * prepared UtilityListRow and opening its visit on activation.
     */
    let { row, onOpenHistory }: UtilityRowProps = $props();
</script>

{#if row.historyEntry}
    {@const entry = row.historyEntry}
    <button class="utility-row" aria-label={row.accessibilityLabel} onclick={() => onOpenHistory(entry)}>
        <span class="utility-row-icon"><SymbolIcon name="globe" size={16} /></span>
        <span class="utility-row-text">
            <span class="utility-row-title">{row.title}</span>
            <span class="utility-row-subtitle">{row.subtitle}</span>
        </span>
        {#if row.trailingSymbol}
            <span class="utility-row-trailing tertiary"><SymbolIcon name={row.trailingSymbol} size={13} /></span>
        {/if}
    </button>
{/if}
