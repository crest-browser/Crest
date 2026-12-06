<script lang="ts">
    import { untrack } from "svelte";

    import type { SpaceState } from "@crest/contracts";

    import type { Session } from "../../Session";
    import ChromeButton from "../../shell/ChromeButton.svelte";
    import { ChromeButtonPress } from "../../shell/ChromeButtonPress";
    import type { CoreMenuPresenter } from "../../shell/ContextMenu/CoreMenuPresenter";
    import { SpaceIdentityIcon } from "../../spaces/SpaceIdentity";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityPresentation } from "../UtilityPresentation.svelte";
    import { LibrarySearchModel } from "./LibrarySearchModel.svelte";
    import "./library.css";

    /**
     * The search of a Space's Library, as the Mac's BrowserUtilitySearchToolbar
     * draws it for a Space: in the address field's place and its look, led by
     * the Space's crest, the prompt centred on the field, and ending with the
     * switch between rows and tiles and the filter menu.
     */
    let {
        session,
        presentation,
        menus,
        space,
    }: {
        session: Session;
        /** The window's Library, whose search and filter this edits. */
        presentation: UtilityPresentation;
        /** The window's menus, which the filter menu opens on. */
        menus: CoreMenuPresenter;
        /** The Space whose Library this searches. */
        space: SpaceState;
    } = $props();

    const model = new LibrarySearchModel(
        untrack(() => session),
        untrack(() => presentation),
        untrack(() => menus),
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
    <span class="library-search-accessories" {@attach (node) => model.attachControlsEscape(node)}>
        <ChromeButton
            symbol={model.nextLayout.symbol}
            label={model.nextLayout.showTitle}
            className="library-layout-switch"
            size={12}
            onClick={() => model.switchLayout()}
        />
        <button
            type="button"
            class="chrome-button library-filter"
            aria-label={model.filterLabel}
            aria-haspopup="menu"
            {...{ "aria-description": model.filterTitle }}
            title={model.filterLabel}
            onclick={(event) => model.openFilterMenu(event.currentTarget)}
            {@attach ChromeButtonPress.surface}
        >
            <SymbolIcon name="line.3.horizontal.decrease" size={12} />
        </button>
    </span>
</div>
