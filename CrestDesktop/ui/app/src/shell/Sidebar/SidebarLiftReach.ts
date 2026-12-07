/**
 * Where a sidebar's rows lift and land: the window's sidebar, over its one
 * Space's page and the cards on show, or the Space manager's board, where the
 * Mac's `BrowserSpaceBoardDrag.rows` lifts a row within its card or onto
 * another Space's card and leaves the window where it is.
 */
export class SidebarLiftReach {
    // #region Static Variables

    /** The window's sidebar: the shown Space's page, its Space tiles and the page row's cards. */
    public static readonly sidebar = new SidebarLiftReach(".sidebar", true, false, true);

    /** The Space manager's board: every presented Space's card, and no cards on show to join. */
    public static readonly board = new SidebarLiftReach(".space-board-cards", false, true, false);

    // #endregion

    // #region Variables

    /** The element around a pressed row whose DOM the lift aims in and which keeps the pointer. */
    public readonly area: string;

    /** Whether a lift may join the cards on show as a split, over the page row. */
    public readonly joinsCards: boolean;

    /** Whether a lift reaches every presented Space's page, each tagged with its Space. */
    public readonly spansSpaces: boolean;

    /** Whether a press picks rows into the window's selection, as the window's sidebar does. */
    public readonly selects: boolean;

    // #endregion

    // #region Constructors

    private constructor(area: string, joinsCards: boolean, spansSpaces: boolean, selects: boolean) {
        this.area = area;
        this.joinsCards = joinsCards;
        this.spansSpaces = spansSpaces;
        this.selects = selects;
    }

    // #endregion

    // #region Actions - Reading

    /** The Space whose page holds `element`, or null outside a page tagged with its Space. */
    public static spaceOf(element: Element | null | undefined): string | null {
        return element?.closest<HTMLElement>("[data-space-page]")?.dataset.spacePage ?? null;
    }

    // #endregion
}
