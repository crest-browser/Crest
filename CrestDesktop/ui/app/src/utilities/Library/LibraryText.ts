import { UtilitySurface } from "@crest/contracts";

/**
 * What the Library says beyond the core's words for its surfaces, as the
 * Mac's `SpaceSidebarLibraryPageTiles`, `SpaceSidebarLibraryViewPicker` and
 * `BrowserUtilityListBlankState` say it, in the Mac's own words, which the
 * core's catalog doesn't carry yet.
 */
export class LibraryText {
    // #region Static Variables

    /** The row of places the Library opens, under its search. */
    public static readonly pages = "Library Pages";

    /** The row that picks what the Library lists. */
    public static readonly views = UtilitySurface.library.title;

    /** What the Library says while its rows are still being prepared. */
    public static readonly loading = "Loading…";

    // #endregion

    // #region Constructors

    private constructor() {}

    // #endregion
}
