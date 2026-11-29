namespace CrestCore.Contracts;

/// The words of an extension's install review, as the Mac's
/// `BrowserChromeWebStoreInstallView` shows them. Each member's `Text` is the
/// Mac's String Catalog key for the same words, so both platforms read one
/// translation. A label travels as its index in `All`, so `All` is
/// append-only.
public sealed class ExtensionReviewLabel {
    #region Static Variables

    /// How the words spell an argument.
    private const string TextPlaceholder = "%@";

    /// The button that installs the extension the person reviewed.
    public static readonly ExtensionReviewLabel AddExtension = new(name: "addExtension", text: "Add Extension");

    /// The name of the row that says which Space the extension installs in.
    public static readonly ExtensionReviewLabel InstallIn = new(name: "installIn", text: "Install In");

    /// That row's value, naming the Space.
    public static readonly ExtensionReviewLabel NamedSpace = new(name: "namedSpace", text: "%@ Space");

    /// The name of the row that gives the package's version.
    public static readonly ExtensionReviewLabel Version = new(name: "version", text: "Version");

    /// The heading that opens the access the package asks for.
    public static readonly ExtensionReviewLabel ReviewAccess = new(name: "reviewAccess", text: "Review Access and Compatibility");

    /// The button that chooses other Spaces to install a copy in.
    public static readonly ExtensionReviewLabel ChooseCopies = new(name: "chooseCopies", text: "Install in other Spaces…");

    /// Every label, in wire order.
    public static IReadOnlyList<ExtensionReviewLabel> All { get; } = [AddExtension, InstallIn, NamedSpace, Version, ReviewAccess, ChooseCopies];

    #endregion

    #region Variables

    /// The label's stable name.
    public string Name { get; }

    /// The English words, plain or with a `%@` placeholder, which are also
    /// their catalog key.
    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private ExtensionReviewLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    /// The label with `name`, or null when no label carries it.
    public static ExtensionReviewLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion

    #region Actions - Text

    /// The label's words, which take no argument.
    public PromptText Plain() {
        Require(placeholders: 0);
        return new ExtensionReviewLabelText(this);
    }

    /// The label's words with `argument` in their one placeholder.
    public PromptText Naming(PromptText argument) {
        ArgumentNullException.ThrowIfNull(argument);
        Require(placeholders: 1);
        return new ExtensionReviewNamedText(this, argument);
    }

    /// Refuses words that do not spell `placeholders` arguments.
    private void Require(int placeholders) {
        if (Text.Split(TextPlaceholder).Length - 1 != placeholders)
            throw new InvalidOperationException($"{Name} does not take {placeholders} arguments.");
    }

    #endregion
}
