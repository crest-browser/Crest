import { getContext, setContext } from "svelte";

import type { PaletteMorph } from "./PaletteMorph.svelte";

/** Standalone pickers can observe the palette without loading a browser window's address editor. */
export class PaletteContext {
    // #region Static Variables

    public static get current(): PaletteMorph | undefined {
        return getContext(PaletteContext);
    }

    // #endregion

    // #region Actions - Hosting

    public static provide(morph: PaletteMorph): void {
        setContext(PaletteContext, morph);
    }

    // #endregion
}
