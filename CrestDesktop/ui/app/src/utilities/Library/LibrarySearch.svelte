<script lang="ts">
    import { untrack } from "svelte";

    import type { SpaceState } from "@crest/contracts";

    import { SpaceIdentityIcon } from "../../spaces/SpaceIdentity";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityPresentation } from "../UtilityPresentation.svelte";
    import { LibrarySearchModel } from "./LibrarySearchModel.svelte";
    import "./library.css";

    /**
     * The search of a Space's Library, as the Mac's BrowserUtilitySearchToolbar
     * draws it for a Space: in the address field's place and its look, led by
     * the Space's crest, the prompt centred on the field.
     */
    let { presentation, space }: { presentation: UtilityPresentation; space: SpaceState } = $props();

    const model = new LibrarySearchModel(
        untrack(() => presentation),
        {
            get space() {
                return space;
            },
        },
    );
</script>

<div class="address-field library-search" role="search" data-testid="library-search">
    <span class="library-search-crest" aria-hidden="true">
        <span class="library-search-crest-growth" {@attach (node) => model.growCrest(node)}>
            <SpaceIdentityIcon
                symbol={model.space.settings.symbol}
                branding={model.space.settings.look}
                paint={model.space.settings.paint}
                size={16}
            />
        </span>
    </span>
    <input
        class="library-search-input"
        placeholder={model.prompt}
        aria-label={model.prompt}
        value={model.searchText}
        spellcheck={false}
        oninput={(event) => model.search(event.currentTarget.value)}
        onkeydown={(event) => model.handleKeydown(event)}
    />
    {#if model.hasSearchText}
        <button
            type="button"
            class="library-search-clear"
            aria-label={model.clearLabel}
            title={model.clearLabel}
            onclick={() => model.clear()}
        >
            <SymbolIcon name="xmark.circle.fill" size={13} />
        </button>
    {/if}
    {#if !model.hasSearchText}<span class="library-search-balance"></span>{/if}
</div>
