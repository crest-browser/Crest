<script lang="ts">
    import type { SpaceState, UtilitySurface } from "@crest/contracts";

    import { FitsLayout } from "../../guide/FitsLayout.svelte";
    import type { Session } from "../../Session";
    import { SpacePickerTone } from "../../spaces/SpacePickerTone";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityPresentation } from "../UtilityPresentation.svelte";
    import { LibraryText } from "./LibraryText";
    import "./library.css";

    /**
     * The row under the Library's search that picks what it lists, as the
     * Mac's SpaceSidebarLibraryViewPicker: everything on one timeline, or one
     * of its lists on its own, in the Space picker's well with its concentric
     * corners, the chosen view on what the selected tab style draws. Each
     * segment is as wide as what it shows and an equal share of the room
     * left; a sidebar too narrow for the names shows their symbols.
     */
    let {
        session,
        presentation,
        space,
        surface,
    }: {
        session: Session;
        /** The window's Library, which a segment shows another view of. */
        presentation: UtilityPresentation;
        /** The Space whose colours the well lies on. */
        space: SpaceState;
        /** The view shown. */
        surface: UtilitySurface;
    } = $props();

    const fits = new FitsLayout();
    const well = $derived(SpacePickerTone.over(session.paints.toneOf(space).readsLight).wellFill);
</script>

{#snippet segments(showsTitles: boolean, probe: boolean)}
    {#each presentation.libraryViews as view (view.name)}
        {@const selected = view === surface}
        <button
            type="button"
            class={["library-view-segment", selected && "selected"]}
            data-testid={probe ? undefined : `library-view-${view.name}`}
            aria-label={view.libraryViewTitle}
            aria-pressed={selected}
            title={view.libraryViewTitle}
            tabindex={probe ? -1 : undefined}
            onclick={() => presentation.present(view)}
        >
            <span class="row-selection" aria-hidden="true"></span>
            {#if showsTitles}
                <span class="library-view-title">{view.libraryViewTitle}</span>
            {:else}
                <SymbolIcon name={view.symbol} size={14} />
            {/if}
        </button>
    {/each}
{/snippet}

<div
    class="library-view-picker"
    role="group"
    aria-label={LibraryText.views}
    style:--library-well={well}
    {@attach (element) => fits.attachRoom(element)}
>
    {@render segments(fits.fits, false)}
    <div
        class="library-view-picker library-fits-probe"
        aria-hidden="true"
        inert
        {@attach (element) => fits.attachProbe(element)}
    >
        {@render segments(true, true)}
    </div>
</div>
