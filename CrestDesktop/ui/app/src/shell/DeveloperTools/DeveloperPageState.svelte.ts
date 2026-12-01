import { DeveloperViewportPreset, type DeveloperViewportSize } from "@crest/contracts";

/** Presentation carried by one live page, as in BrowserPage on the Mac. */
export class DeveloperPageState {
    // #region Variables

    public override = $state<boolean | null>(null);
    public viewport = $state.raw<DeveloperViewportSize | null>(null);
    public preset = $state.raw(DeveloperViewportPreset.normal);
    public selectingRegion = $state(false);

    // #endregion
}
