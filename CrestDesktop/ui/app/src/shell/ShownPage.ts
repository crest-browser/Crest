/**
 * The page the window's focused card shows, which takes the keyboard back
 * when the palette, a Peek or the recent-tab switcher goes: its embedded
 * page, or the Start Page's own palette.
 */
export class ShownPage {
    // #region Static Variables

    /** The focused card of the Space the window shows, never one a slide passes. */
    private static readonly focusedCard = ".space-content-page.live .page-column.focused .page-card:not(.passive)";

    /** The page that fills the screen, whichever card or Peek it came from. */
    private static readonly filling = ".page-fullscreen .page-frame-fullscreen";

    // #endregion

    // #region Actions - Focus

    /** Gives the shown page the keyboard. */
    public static focus(): void {
        const card = ShownPage.focusedCard;
        const shown =
            document.querySelector<HTMLElement>(ShownPage.filling) ??
            document.querySelector<HTMLElement>(`${card} .page-frame:not([data-hidden])`) ??
            document.querySelector<HTMLElement>(`${card} .start-page .palette-input input`) ??
            document.querySelector<HTMLElement>(card);
        shown?.focus();
    }

    // #endregion
}
