namespace CrestCore.Contracts;

/// The border drawn around a crest.
public sealed class CrestTrim {
    #region Types

    /// Each platform draws each border, so its renderer switches over the kind.
    public enum Kinds { None, Shield, Line, DoubleLine, Laurel, Sunburst, DoubleRing, Seal, Beaded }

    #endregion

    #region Static Variables

    public static readonly CrestTrim None = new(kind: Kinds.None, name: "none", title: "None", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestTrim Shield = new(kind: Kinds.Shield, name: "shield", title: "Shield", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestTrim Line = new(kind: Kinds.Line, name: "line", title: "Line", drawnSince: CrestVocabulary.Studio);
    public static readonly CrestTrim DoubleLine = new(kind: Kinds.DoubleLine, name: "doubleLine", title: "Double Line",
        drawnSince: CrestVocabulary.Studio);
    public static readonly CrestTrim Laurel = new(kind: Kinds.Laurel, name: "laurel", title: "Laurel", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestTrim Sunburst = new(kind: Kinds.Sunburst, name: "sunburst", title: "Sunburst",
        drawnSince: CrestVocabulary.Baseline, isCounted: true);
    public static readonly CrestTrim DoubleRing = new(kind: Kinds.DoubleRing, name: "doubleRing", title: "Double Ring",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestTrim Seal = new(kind: Kinds.Seal, name: "seal", title: "Seal", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestTrim Beaded = new(kind: Kinds.Beaded, name: "beaded", title: "Beaded", drawnSince: CrestVocabulary.Studio,
        isCounted: true);

    public static IReadOnlyList<CrestTrim> All { get; } = [None, Shield, Line, DoubleLine, Laurel, Sunburst, DoubleRing, Seal, Beaded];

    /// The borders More Customization offers, in the order its gallery shows them, as the Mac's `CrestTrim.offered`.
    internal static IReadOnlyList<CrestTrim> Offered { get; } = [None, Line, DoubleLine, Laurel, Sunburst, DoubleRing, Beaded];

    #endregion

    #region Variables

    public Kinds Kind { get; }
    public string Name { get; }

    /// The border's name in the gallery.
    [Localized]
    public string Title { get; }

    /// The first vocabulary that draws the border.
    public CrestVocabulary DrawnSince { get; }

    /// Whether the border is made of repeated elements, and so reads the
    /// crest's trim detail.
    public bool IsCounted { get; }

    #endregion

    #region Constructors

    private CrestTrim(Kinds kind, string name, string title, CrestVocabulary drawnSince, bool isCounted = false) {
        Kind = kind;
        Name = name;
        Title = title;
        DrawnSince = drawnSince;
        IsCounted = isCounted;
    }

    #endregion

    #region Actions - Lookup

    public static CrestTrim? Named(string? name) => All.FirstOrDefault(trim => trim.Name == name);

    #endregion
}
