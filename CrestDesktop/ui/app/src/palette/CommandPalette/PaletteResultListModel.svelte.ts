import { untrack } from "svelte";

import type { PaletteInteraction } from "../PaletteInteraction.svelte";
import type { PaletteListView } from "./PaletteListView";

// #region Types

/** What the result list follows: the palette whose keyboard moves the selection, and the list that scrolls to it. */
export interface PaletteResultListSource {
    readonly model: PaletteInteraction;
    readonly list: PaletteListView;
}

// #endregion

/**
 * The palette's results as they scroll: each time the keyboard moves the
 * selection, the list scrolls the selected row into view. Make it during the
 * result list's initialization.
 */
export class PaletteResultListModel {
    // #region Variables

    /** The element the results scroll in. */
    public element: HTMLDivElement | undefined;

    // #endregion

    // #region Constructors

    /** Scrolls `source.list` as `source.model`'s keyboard moves. */
    public constructor(source: PaletteResultListSource) {
        this.element = $state();
        $effect(() => {
            void source.model.keyboardRevision;
            const native = this.element;
            untrack(() => source.list.scroll(native));
        });
    }

    // #endregion
}
