namespace CrestCore.Contracts;

/// How many figures a crest repeats, and how.
public sealed class CrestChargeLayout {
    #region Types

    /// Each platform places each arrangement's figures, so its renderer switches over the kind.
    public enum Kinds { Single, Paired, Trio, Quad, Ring }

    #endregion

    #region Static Variables

    public static readonly CrestChargeLayout Single = new(kind: Kinds.Single, name: "single", title: "One",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestChargeLayout Paired = new(kind: Kinds.Paired, name: "paired", title: "Two",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestChargeLayout Trio = new(kind: Kinds.Trio, name: "trio", title: "Three",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestChargeLayout Quad = new(kind: Kinds.Quad, name: "quad", title: "Four", drawnSince: CrestVocabulary.Studio);
    public static readonly CrestChargeLayout Ring = new(kind: Kinds.Ring, name: "ring", title: "Ring", drawnSince: CrestVocabulary.Studio);

    public static IReadOnlyList<CrestChargeLayout> All { get; } = [Single, Paired, Trio, Quad, Ring];

    /// The arrangements More Customization offers, in the order its gallery shows them, as the Mac's `CrestChargeLayout.offered`.
    internal static IReadOnlyList<CrestChargeLayout> Offered { get; } = [Single, Paired, Trio];

    #endregion

    #region Variables

    public Kinds Kind { get; }
    public string Name { get; }

    /// The term's name in the Studio.
    [Localized]
    public string Title { get; }

    /// The first vocabulary that draws it.
    public CrestVocabulary DrawnSince { get; }

    #endregion

    #region Constructors

    private CrestChargeLayout(Kinds kind, string name, string title, CrestVocabulary drawnSince) {
        Kind = kind;
        Name = name;
        Title = title;
        DrawnSince = drawnSince;
    }

    #endregion

    #region Actions - Lookup

    public static CrestChargeLayout? Named(string? name) => All.FirstOrDefault(chargeLayout => chargeLayout.Name == name);

    #endregion
}
