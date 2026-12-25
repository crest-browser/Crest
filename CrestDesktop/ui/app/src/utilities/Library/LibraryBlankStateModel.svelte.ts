import { DesignMotion, DesignOpacity } from "@crest/contracts";

import { Timed } from "../../animation/Timed";

/**
 * What the Library shows while its rows are being prepared, as the Mac's
 * `BrowserUtilityListBlankState`: nothing, unless preparing takes long enough
 * to notice. Where the Mac then shows a small spinner, the desktop runs the
 * page-loading shimmer down the list, after the page-loading cue's delay and
 * on its passes, and none where the person asked for less motion.
 */
export class LibraryBlankStateModel {
    // #region Variables

    /** Whether preparing has run long enough to show it is under way. */
    public showsShimmer = $state(false);

    /** One pass of the shimmer down the list, the page-loading shimmer's. */
    public readonly shimmerDuration = `${DesignMotion.pageLoadingShimmerMilliseconds}ms`;

    /** How strong the shimmer's band runs at its peak, as the page-loading shimmer's over a dark page. */
    public readonly shimmerPeak = `${DesignOpacity.pageLoadingShimmerDark}`;

    // #endregion

    // #region Constructors

    public constructor() {
        $effect(() => {
            const cue = setTimeout(() => {
                this.showsShimmer = !Timed.reducesMotion();
            }, DesignMotion.pageLoadingCueMilliseconds);
            return () => clearTimeout(cue);
        });
    }

    // #endregion
}
