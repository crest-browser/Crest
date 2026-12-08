import { PaletteLabel, SettingsLabel, SetupLabel, SidebarLabel } from "@crest/contracts";

/**
 * What the Space manager says, as the Mac's `BrowserSpaceManager`, its bar,
 * options and cards say it: the core's labels where it has them, and the
 * Mac's own words for the rest, which the core's catalog doesn't carry yet.
 */
export class SpaceBoardText {
    // #region Static Variables

    /** The Space manager's name, in its bar and on Settings' row that opens it. */
    public static readonly spaces = SidebarLabel.spaces.text;

    public static readonly newSpace = SetupLabel.newSpace.text;
    public static readonly done = "Done";
    public static readonly options = "Space Manager Options";
    public static readonly animation = "Animation";
    public static readonly instant = SettingsLabel.instant.text;
    public static readonly normal = "Normal";
    public static readonly deleteSpace = "Delete Space";
    public static readonly spaceSettings = "Space Settings";
    public static readonly moveSpace = "Move Space";
    public static readonly close = PaletteLabel.close.text;

    /** The help on Settings' Spaces row. */
    public static readonly opensBoard = "Open the Space manager";

    // #endregion

    // #region Constructors

    private constructor() {}

    // #endregion
}
