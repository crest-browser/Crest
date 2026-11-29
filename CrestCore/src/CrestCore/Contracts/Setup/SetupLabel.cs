namespace CrestCore.Contracts;

/// The words Setup shows that belong to no step or button of its walk: its
/// welcome's heading, its window's title, and what assistive technologies
/// call its row of step chips and the wait while Crest starts. Each member's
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

    public static IReadOnlyList<SetupLabel> All { get; } = [WelcomeTitle, WindowTitle, Steps, Starting];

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
