<script lang="ts">
    import type { PaletteRankedRow, ShortcutBinding, TabState } from "@crest/contracts";
    import { motion as tokens } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import { ShortcutKeys } from "../../core/ShortcutKeys";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { TabIconImages } from "../../TabIconImages";
    import type { PaletteInteraction } from "../PaletteInteraction.svelte";
    import type { PaletteListView } from "./PaletteListView";
    import ProviderIcon from "./ProviderIcon.svelte";

    let {
        model,
        row: ranked,
        bindings,
        tabs,
        list,
    }: {
        model: PaletteInteraction;
        row: PaletteRankedRow;
        bindings: readonly ShortcutBinding[];
        tabs: readonly TabState[];
        list: PaletteListView;
    } = $props();

    const row = $derived(ranked.row);
    const index = $derived(list.index(ranked));
    const selected = $derived(ranked.id === model.selectedId);
    const intent = $derived(ranked.isProminent);
    const opening = $derived(selected ? model.choice(ranked).opening : null);

    /** A tab row wears its tab's icon; a provider row the provider's; any other its symbol. */
    const tab = $derived(row.tabId ? tabs.find((candidate) => candidate.id === row.tabId) : undefined);
    const icon = $derived(row.tabId ? TabIconImages.cached(row.tabId) : null);

    /**
     * What a row says at its end: where it opens while keys are held, else a
     * command's keys, else its kind in the blended list, else what choosing it
     * does.
     */
    const keys = $derived(row.command ? bindings.find((binding) => binding.command === row.command)?.keys : null);
    const blurred = { opacity: 0, blur: 4 };
</script>

<!-- svelte-ignore a11y_click_events_have_key_events, a11y_interactive_supports_focus -->
<div
    class={["palette-row", selected && "selected"]}
    data-index={index}
    id={list.option(index)}
    role="option"
    aria-selected={selected}
    aria-label={row.title}
    onmousemove={(event) => list.hover(ranked, event)}
    onmousedown={(event) => list.press(ranked, event)}
    onclick={(event) => list.click(ranked, event)}
>
    <span class={["palette-row-icon", intent && "intent"]}>
        {#if icon}
            <img src={icon} width={20} height={20} alt="" />
        {:else}
            {#if row.provider}
                <ProviderIcon provider={row.provider} size={intent ? 18 : 20} />
            {:else}
                <SymbolIcon name={tab?.symbol ?? row.symbol} size={intent ? 18 : 16} />
            {/if}
        {/if}
    </span>
    <div class="palette-row-text">
        <div class="palette-row-title">{row.title}</div>
        {#if row.subtitle}
            <div class="palette-row-detail">{row.subtitle}</div>
        {/if}
    </div>
    <span class="palette-row-spacer"></span>
    <!-- Where it opens keeps a block of its own, ahead of what replaces it, so it lifts out of the row where it stood
       before the replacement comes in, as Motion's popLayout measured it. -->
    {#if opening?.title}
        <span
            class="palette-row-opening"
            in:Presence.transition={{ pose: blurred, timing: tokens.hover, reduced: blurred }}
            out:Presence.transition={{ pose: blurred, timing: tokens.hover, reduced: blurred, pop: true }}
        >
            {opening.title}
        </span>
    {/if}
    {#if !opening?.title}
        {#if keys}
            <span class="palette-shortcut">{new ShortcutKeys(keys).text}</span>
        {:else}
            {#if ranked.showsCategory}
                <span class="palette-row-kind">{row.kind.label}</span>
            {:else}
                {#if row.kind.action}<span class="palette-row-kind">{row.kind.action}</span>{/if}
            {/if}
        {/if}
    {/if}
    <SymbolIcon
        name={opening?.symbol ?? (intent ? ranked.primary.opening.symbol : "arrow.right")}
        size={intent ? 12 : 14}
        class="palette-row-end"
    />
</div>
