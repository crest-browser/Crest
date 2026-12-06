import { MenuLabel, SidebarLabel } from "@crest/contracts";

import { SpaceBoardState } from "../../library/SpaceBoard/SpaceBoardState.svelte";
import type { Session } from "../../Session";
import { WindowSettings } from "../../settings/WindowSettings";

/**
 * A place the Library opens rather than lists in the sidebar, as the Mac's
 * `BrowserLibraryPage`: the Space manager, which lays every Space out over
 * the window, or Settings, in a tab of its own. Each page carries what its
 * tile shows and how it opens; the Library stays open beside it.
 */
export class LibraryPage {
    // #region Static Variables

    /** Every Space as a card over the window, to arrange the Spaces and move what they hold (`PresentSpaceManager`). */
    public static readonly spaces = new LibraryPage(
        "spaces",
        SidebarLabel.spaces.text,
        "rectangle.split.3x1",
        (session) => SpaceBoardState.of(session)?.present(),
    );

    /** Settings, for Crest and for each Space, in its tab. */
    public static readonly settings = new LibraryPage("settings", MenuLabel.settings.text, "gearshape", (session) => {
        WindowSettings.of(session)?.open();
    });

    /** The pages the Library offers, in the order it shows them. */
    public static readonly all: readonly LibraryPage[] = Object.freeze([LibraryPage.spaces, LibraryPage.settings]);

    // #endregion

    // #region Variables

    public readonly name: string;
    public readonly title: string;
    public readonly symbol: string;
    private readonly opening: (session: Session) => void;

    // #endregion

    // #region Constructors

    private constructor(name: string, title: string, symbol: string, opening: (session: Session) => void) {
        this.name = name;
        this.title = title;
        this.symbol = symbol;
        this.opening = opening;
    }

    // #endregion

    // #region Actions - Opening

    /** Opens the page in the window `session` stands for. */
    public open(session: Session): void {
        this.opening(session);
    }

    // #endregion
}
