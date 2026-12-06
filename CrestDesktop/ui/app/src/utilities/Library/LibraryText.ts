import { UtilitySurface } from "@crest/contracts";

/**
 * What the Library says beyond the core's words for its surfaces, as the
 * Mac's `SpaceSidebarLibraryPageTiles`, `SpaceSidebarLibraryViewPicker`,
 * `BrowserUtilityListBlankState` and `BrowserSidebarLibraryButton` say it,
 * in the Mac's own words, which the core's catalog doesn't carry yet.
 */
export class LibraryText {
    // #region Static Variables

    /** The row of places the Library opens, under its search. */
    public static readonly pages = "Library Pages";

    /** The row that picks what the Library lists. */
    public static readonly views = UtilitySurface.library.title;

    /** What the Library says while its rows are still being prepared. */
    public static readonly loading = "Loading…";

    /** The row topping the Library button's list while the button opens the newest file. */
    public static readonly openLibrary = "Open Library";

    // #endregion

    // #region Constructors

    private constructor() {}

    // #endregion

    // #region Actions - Wording

    /** The Library button's name while it opens the file `filename`, the top of its pile. */
    public static openFile(filename: string): string {
        return `Open ${filename}`;
    }

    // #endregion
}
