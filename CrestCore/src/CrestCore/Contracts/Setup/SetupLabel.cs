namespace CrestCore.Contracts;

/// The words Setup shows that belong to no step or button of its walk: its
/// welcome's heading, its window's title, what assistive technologies call
/// its row of step chips and the wait while Crest starts, the words of its
/// Space, Spaces and home pages, and what its preview of the browser window
/// is called and calls its controls. Each member's
/// `Text` is the Mac's String Catalog key for the same words where the Mac
/// shows them, so both platforms read one translation. A label travels as its
/// index in `All`, so `All` is append-only.
public sealed class SetupLabel {
    #region Static Variables

    /// The welcome's heading, as `BrowserSetupLanding` greets the person.
    public static readonly SetupLabel WelcomeTitle = new(name: "welcomeTitle", text: "Welcome to Crest");

    /// The title of the window Setup shows in, as `BrowserOnboardingWindowActivation.windowTitle` names it.
    public static readonly SetupLabel WindowTitle = new(name: "windowTitle", text: "Crest Setup");

    /// What assistive technologies call the row of step chips, as `BrowserSetupStepChips` labels it.
    public static readonly SetupLabel Steps = new(name: "steps", text: "Setup steps");

    /// What assistive technologies call the wait after the last step, while
    /// Crest opens its windows, where a platform shows that wait.
    public static readonly SetupLabel Starting = new(name: "starting", text: "Starting Crest");

    /// What assistive technologies call the still preview of the browser
    /// window beside the steps, as `BrowserSetupLiveWindow` labels it.
    public static readonly SetupLabel Preview = new(name: "preview", text: "Preview of Crest");

    /// What assistive technologies call the preview's Space menu button, as
    /// `BrowserSpaceHeaderActionsMenu` names it.
    public static readonly SetupLabel PreviewSpaceActions = new(name: "previewSpaceActions", text: "Space Actions");

    /// What assistive technologies call the preview's sidebar button, as
    /// `BrowserSidebarToggleAction` names hiding the sidebar.
    public static readonly SetupLabel PreviewHideSidebar = new(name: "previewHideSidebar", text: "Hide Sidebar");

    /// What a Space's page shows when its Space has gone, as
    /// `BrowserSetupSpacePage` shows it.
    public static readonly SetupLabel NoSpaceToEdit = new(name: "noSpaceToEdit", text: "No Space to Edit");

    /// A Space's page's heading while its name is empty.
    public static readonly SetupLabel UntitledSpace = new(name: "untitledSpace", text: "Untitled Space");

    /// The title and prompt of a Space's name field.
    public static readonly SetupLabel SpaceName = new(name: "spaceName", text: "Name");

    /// The heading over a Space's color wells and palettes.
    public static readonly SetupLabel SpaceColors = new(name: "spaceColors", text: "Colors");

    /// The heading over a Space's icon picker.
    public static readonly SetupLabel SpaceIcon = new(name: "spaceIcon", text: "Icon");

    /// The button under a Space's Sub-Spaces that adds one, as
    /// `BrowserSetupSpacesPage` names it.
    public static readonly SetupLabel AddSubSpace = new(name: "addSubSpace", text: "Add Sub-Space");

    /// What assistive technologies call that button, `%@` standing for its
    /// Space's name.
    public static readonly SetupLabel AddSubSpaceTo = new(name: "addSubSpaceTo", text: "Add a Sub-Space to %@");

    /// What assistive technologies call a Sub-Space's row, `%@` standing for
    /// its name.
    public static readonly SetupLabel SubSpaceRow = new(name: "subSpaceRow", text: "%@, Sub-Space");

    /// What the Spaces page says of Sub-Spaces under its list.
    public static readonly SetupLabel SubSpacesExplained = new(name: "subSpacesExplained",
        text: "A Sub-Space shares its Space’s sign-ins and history, with tabs and a look of its own.");

    /// The button under the Spaces that adds one.
    public static readonly SetupLabel NewSpace = new(name: "newSpace", text: "New Space");

    /// The title of the home page's search engine picker, as
    /// `BrowserSetupHomePage` names it.
    public static readonly SetupLabel SearchWith = new(name: "searchWith", text: "Search with");

    /// What a page says of a change the core refused for a reason it gives no
    /// words of its own, as the Mac's `Rejection.unexplained` says it.
    public static readonly SetupLabel Unexplained = new(name: "unexplained", text: "Crest couldn’t complete that. Try again.");

    public static IReadOnlyList<SetupLabel> All { get; } = [WelcomeTitle, WindowTitle, Steps, Starting, Preview,
        PreviewSpaceActions, PreviewHideSidebar, NoSpaceToEdit, UntitledSpace, SpaceName, SpaceColors, SpaceIcon,
        AddSubSpace, AddSubSpaceTo, SubSpaceRow, SubSpacesExplained, NewSpace, SearchWith, Unexplained];

    #endregion

    #region Variables

    public string Name { get; }

    /// The English words, which are also their catalog key.
    [Localized]
    public string Text { get; }

    #endregion

    #region Constructors

    private SetupLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    public static SetupLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion
}
