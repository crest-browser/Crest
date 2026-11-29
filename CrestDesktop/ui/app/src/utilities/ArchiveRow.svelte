<script lang="ts">
    import { TabIcon } from "../shell/Sidebar";
    import SymbolIcon from "../SymbolIcon.svelte";
    import type { UtilityRowProps } from "./UtilityRowView";

    /**
     * One archived tab row in the sidebar's Archive list, drawing the core's
     * prepared UtilityListRow and restoring its tab on activation.
     */
    let { row, session, onRestore }: UtilityRowProps = $props();
</script>

{#if row.archivedTab}
    {@const archived = row.archivedTab}
    <button class="utility-row" aria-label={row.accessibilityLabel} onclick={() => onRestore(archived)}>
        <span class="utility-row-icon"><TabIcon {session} tab={archived.tab} pageId={null} /></span>
        <span class="utility-row-text">
            <span class="utility-row-title">{row.title}</span>
            <span
                class="utility-row-subtitle"
                style:color={row.subtitleTone
                    ? `var(--status-${row.subtitleTone.name}, var(--fg-secondary))`
                    : "var(--fg-secondary)"}
            >
                {#if row.subtitleSymbol}<SymbolIcon
                        name={row.subtitleSymbol}
                        size={9}
                        strokeWidth={2.5}
                    />{/if}{` ${row.subtitle}`}
            </span>
        </span>
        {#if row.trailingSymbol}
            <span class="utility-row-trailing"><SymbolIcon name={row.trailingSymbol} size={13} /></span>
        {/if}
    </button>
{/if}
