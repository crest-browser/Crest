namespace CrestCore.Contracts;

/// The fixed words the find bar shows and speaks, apart from what
/// `FindBarStatus` names. Each member's `Text` is its String Catalog key. The
/// two match-position templates carry two `%lld` placeholders (`ordinal`,
/// `total`), which the contract generator does not accept under
/// `[Localized(AllowsFormat = true)]`, so they are exposed as static constants
/// carrying their exact String Catalog keys. `All` is append-only.
public sealed class FindLabel {
    #region Static Variables

    /// The match-position caption template (`ordinal`, `total`) and its String
    /// Catalog key.
    public const string MatchPosition = "%lld of %lld";

    /// The spoken match-position template (`ordinal`, `total`) and its String
    /// Catalog key.
    public const string MatchPositionSpoken = "Match %lld of %lld";

    /// The placeholder and accessibility label for the find query field.
    public static readonly FindLabel FindPrompt = new(name: "findPrompt", text: "Find in Page");

    /// The control that steps to the previous match.
    public static readonly FindLabel PreviousMatch = new(name: "previousMatch", text: "Previous Match");

    /// The control that steps to the next match.
    public static readonly FindLabel NextMatch = new(name: "nextMatch", text: "Next Match");

    /// The control that closes the find bar.
    public static readonly FindLabel CloseFind = new(name: "closeFind", text: "Close Find");

    /// Every localized find label, in the order their wire tags count.
    public static IReadOnlyList<FindLabel> All { get; } = [FindPrompt, PreviousMatch, NextMatch, CloseFind];

    #endregion

    #region Variables

    /// The label's stored spelling, which names it at the wire boundary.
    public string Name { get; }

    /// The English words, which are also their String Catalog key.
    [Localized]
    public string Text { get; }

    #endregion

    #region Constructors

    private FindLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    /// The label `name` spells, or null for one this build does not know.
    public static FindLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion
}
