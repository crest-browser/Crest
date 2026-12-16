<script lang="ts">
    import type { SpaceState, UtilitySurface } from "@crest/contracts";

    import type { Session } from "../../Session";
    import { SpacePickerTone } from "../../spaces/SpacePickerTone";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityPresentation } from "../UtilityPresentation.svelte";
    import { LibraryText } from "./LibraryText";
    import "./library.css";

    /** Fixed above the Space switcher, as on the Mac. */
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

    const well = $derived(SpacePickerTone.over(session.paints.toneOf(space).readsLight).wellFill);
</script>

<div class="library-view-picker" role="group" aria-label={LibraryText.views} style:--library-well={well}>
    {#each presentation.libraryViews as view (view.name)}
        {@const selected = view === surface}
        <button
            type="button"
            class={["library-view-segment", selected && "selected"]}
            data-testid={`library-view-${view.name}`}
            aria-label={view.libraryViewTitle}
            aria-pressed={selected}
            title={view.libraryViewTitle}
            onclick={() => presentation.present(view)}
        >
            <span class="row-selection" aria-hidden="true"></span>
            <SymbolIcon name={view.symbol} size={16} />
        </button>
    {/each}
</div>
