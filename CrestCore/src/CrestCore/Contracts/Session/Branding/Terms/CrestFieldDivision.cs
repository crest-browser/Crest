namespace CrestCore.Contracts;

/// How a crest's field is divided.
public sealed class CrestFieldDivision {
    #region Types

    /// Each platform draws each division's geometry, so its renderer switches over the kind.
    public enum Kinds { Plain, PerPale, PerFess, PerBend, PerChevron, Quarterly, PerSaltire, Gyronny, Barry, Paly, Checky }

    #endregion

    #region Static Variables

    // Titles are one word: they caption gallery cards that already show the division.
    public static readonly CrestFieldDivision Plain = new(kind: Kinds.Plain, name: "plain", title: "Plain",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestFieldDivision PerPale = new(kind: Kinds.PerPale, name: "perPale", title: "Vertical",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestFieldDivision PerFess = new(kind: Kinds.PerFess, name: "perFess", title: "Horizontal",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestFieldDivision PerBend = new(kind: Kinds.PerBend, name: "perBend", title: "Diagonal",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestFieldDivision PerChevron = new(kind: Kinds.PerChevron, name: "perChevron", title: "Chevron",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestFieldDivision Quarterly = new(kind: Kinds.Quarterly, name: "quarterly", title: "Quartered",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestFieldDivision PerSaltire = new(kind: Kinds.PerSaltire, name: "perSaltire", title: "Crossed",
        drawnSince: CrestVocabulary.Studio);
    public static readonly CrestFieldDivision Gyronny = new(kind: Kinds.Gyronny, name: "gyronny", title: "Wedges",
        drawnSince: CrestVocabulary.Studio, isCounted: true);
    public static readonly CrestFieldDivision Barry = new(kind: Kinds.Barry, name: "barry", title: "Bars",
        drawnSince: CrestVocabulary.Studio, isCounted: true);
    public static readonly CrestFieldDivision Paly = new(kind: Kinds.Paly, name: "paly", title: "Stripes",
        drawnSince: CrestVocabulary.Studio, isCounted: true);
    public static readonly CrestFieldDivision Checky = new(kind: Kinds.Checky, name: "checky", title: "Checks",
        drawnSince: CrestVocabulary.Studio, isCounted: true);

    public static IReadOnlyList<CrestFieldDivision> All { get; } =
        [Plain, PerPale, PerFess, PerBend, PerChevron, Quarterly, PerSaltire, Gyronny, Barry, Paly, Checky];

    /// The divisions More Customization offers, in the order its gallery shows them, as the Mac's `CrestFieldDivision.offered`.
    internal static IReadOnlyList<CrestFieldDivision> Offered { get; } = [Plain, PerPale, PerFess, PerBend, PerChevron, Quarterly, Barry];

    #endregion

    #region Variables

    public Kinds Kind { get; }
    public string Name { get; }

    /// The division's name in the gallery.
    [Localized]
    public string Title { get; }

    /// The first vocabulary that draws the division.
    public CrestVocabulary DrawnSince { get; }

    /// Whether the division repeats a number of pieces, and so reads the
    /// crest's division count.
    public bool IsCounted { get; }

    #endregion

    #region Constructors

    private CrestFieldDivision(Kinds kind, string name, string title, CrestVocabulary drawnSince, bool isCounted = false) {
        Kind = kind;
        Name = name;
        Title = title;
        DrawnSince = drawnSince;
        IsCounted = isCounted;
    }

    #endregion

    #region Actions - Lookup

    public static CrestFieldDivision? Named(string? name) => All.FirstOrDefault(division => division.Name == name);

    #endregion
}
