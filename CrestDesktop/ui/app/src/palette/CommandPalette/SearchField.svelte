<script lang="ts">
    import { untrack } from "svelte";

    import { PaletteLabel, type PaletteScope, type SearchProvider } from "@crest/contracts";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { PaletteInteraction } from "../PaletteInteraction.svelte";
    import { PaletteInput } from "./PaletteInput.svelte";
    import type { PaletteListView } from "./PaletteListView";
    import { type PaletteOffer, PaletteOfferViews } from "./PaletteOfferViews";
    import ProviderIcon from "./ProviderIcon.svelte";

    let {
        model,
        list,
        embedded,
        inline = false,
        takesFocus = true,
    }: {
        model: PaletteInteraction;
        list: PaletteListView;
        embedded: boolean;
        inline?: boolean;
        takesFocus?: boolean;
    } = $props();

    const field = $derived(new PaletteInput(model, embedded));
    const offers = new PaletteOfferViews({ provider: providerOffer, scope: scopeOffer, completion: completionOffer });
    const offer = $derived(offers.present(model.tab));
    const completion = $derived(model.completion);
    const expanded = $derived(model.rows.length > 0);
    let native = $state<HTMLInputElement>();
    let mirror = $state<HTMLSpanElement>();

    $effect(() => {
        const element = native;
        const bound = field;
        if (element) return untrack(() => bound.attach(element));
    });
    $effect(() => {
        void native;
        const focused = takesFocus;
        const bound = field;
        untrack(() => bound.focus(focused));
    });
    $effect(() => {
        void completion;
        const shadow = mirror;
        untrack(() => field.locateSuffix(shadow));
    });
</script>

{#snippet tabHint()}
    <span class="palette-tab-hint">
        <SymbolIcon name="arrow.right.to.line" size={11} />{PaletteLabel.tabKey.text}
    </span>
{/snippet}

{#snippet leave()}
    <button
        type="button"
        class="palette-chip-close"
        onclick={() => model.leaveScope()}
        title={model.fieldText.leaveSearchTitle ?? undefined}
        aria-label={model.fieldText.leaveSearchLabel ?? undefined}
    >
        <SymbolIcon name="xmark" size={10} />
    </button>
{/snippet}

{#snippet providerPill(provider: SearchProvider, active: boolean)}
    <span class="palette-chip" style:--chip-tint={PaletteOfferViews.tint(provider.color)}>
        <ProviderIcon {provider} />
        <span class="palette-chip-title">{provider.title}</span>
        {#if active}{@render leave()}{/if}
    </span>
{/snippet}

{#snippet scopeChip(scope: PaletteScope, active: boolean)}
    <span class="palette-chip accent">
        <SymbolIcon name={scope.symbol} size={11} />
        <span class="palette-chip-title">{scope.title}</span>
        {#if active}{@render leave()}{/if}
    </span>
{/snippet}

{#snippet providerOffer(view: PaletteOffer)}
    {#if view.provider}
        <span class="palette-offer" title={view.provider.tabHint}>
            {@render providerPill(view.provider.provider, false)}
            {@render tabHint()}
        </span>
    {/if}
{/snippet}

{#snippet scopeOffer(view: PaletteOffer)}
    {#if view.scope}
        <span class="palette-offer" aria-label={view.scope.accessibleTitle}>
            {@render scopeChip(view.scope.scope, false)}
            {@render tabHint()}
        </span>
    {/if}
{/snippet}

{#snippet completionOffer(_view: PaletteOffer)}
    <button
        type="button"
        class="palette-offer"
        title={PaletteLabel.acceptCompletionHelp.text}
        aria-label={PaletteLabel.acceptCompletion.text}
        onmousedown={(event) => event.preventDefault()}
        onclick={() => model.acceptCompletion()}
    >
        {@render tabHint()}
    </button>
{/snippet}

<div class="palette-field">
    {#if !inline}<SymbolIcon name="magnifyingglass" size={19} class="palette-glyph" />{/if}
    {#if model.provider}{@render providerPill(model.provider, true)}{/if}
    {#if model.scope}{@render scopeChip(model.scope, true)}{/if}
    <div class="palette-input">
        <input
            bind:this={native}
            role="combobox"
            aria-label={PaletteLabel.dialogTitle.text}
            aria-autocomplete="list"
            aria-expanded={expanded}
            aria-controls={expanded ? list.id : undefined}
            aria-activedescendant={list.activeOption}
            placeholder={model.fieldText.placeholder}
            spellcheck={false}
            autocomplete="off"
            oninput={() => field.report()}
            onselect={() => field.selectionMoved()}
            onkeydown={(event) => field.keydown(event)}
            onkeyup={() => field.selectionMoved()}
            onmouseup={() => field.selectionMoved()}
            onblur={() => model?.rejectCompletion()}
            oncompositionstart={() => field.compose(true)}
            oncompositionend={() => field.compose(false)}
        />
        {#if completion}
            <span bind:this={mirror} class="palette-mirror" aria-hidden="true"></span>
            {#key completion.suffix}
                <span class="palette-suffix" style:left="{field.left}px" aria-hidden="true">{completion.suffix}</span>
            {/key}
        {/if}
    </div>
    {#if offer?.draw}{@render offer.draw(offer)}{/if}
    {#if !embedded && !inline}
        <button
            type="button"
            class="palette-close"
            title={PaletteLabel.close.text}
            aria-label={PaletteLabel.close.text}
            onclick={() => model.dismiss()}
        >
            <SymbolIcon name="xmark" size={14} />
        </button>
    {/if}
</div>
