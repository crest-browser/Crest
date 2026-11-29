namespace CrestCore.Contracts;

/// The band or cross laid over a crest's field.
public sealed class CrestOrdinary {
    #region Types

    /// Each platform draws each band's path, so its renderer switches over the kind.
    public enum Kinds { None, Pale, Fess, Bend, Chevron, Cross, Saltire, Chief, Bordure, Pall, Pile, Canton, Roundel }

    #endregion

    #region Static Variables

    public static readonly CrestOrdinary None = new(kind: Kinds.None, name: "none", title: "None", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Pale = new(kind: Kinds.Pale, name: "pale", title: "Pale", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Fess = new(kind: Kinds.Fess, name: "fess", title: "Fess", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Bend = new(kind: Kinds.Bend, name: "bend", title: "Bend", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Chevron = new(kind: Kinds.Chevron, name: "chevron", title: "Chevron",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Cross = new(kind: Kinds.Cross, name: "cross", title: "Cross",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Saltire = new(kind: Kinds.Saltire, name: "saltire", title: "Saltire",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Chief = new(kind: Kinds.Chief, name: "chief", title: "Chief",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Bordure = new(kind: Kinds.Bordure, name: "bordure", title: "Bordure",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestOrdinary Pall = new(kind: Kinds.Pall, name: "pall", title: "Pall", drawnSince: CrestVocabulary.Studio);
    public static readonly CrestOrdinary Pile = new(kind: Kinds.Pile, name: "pile", title: "Pile", drawnSince: CrestVocabulary.Studio);
    public static readonly CrestOrdinary Canton = new(kind: Kinds.Canton, name: "canton", title: "Canton",
        drawnSince: CrestVocabulary.Studio);
    public static readonly CrestOrdinary Roundel = new(kind: Kinds.Roundel, name: "roundel", title: "Roundel",
        drawnSince: CrestVocabulary.Studio);

    public static IReadOnlyList<CrestOrdinary> All { get; } =
        [None, Pale, Fess, Bend, Chevron, Cross, Saltire, Chief, Bordure, Pall, Pile, Canton, Roundel];

    /// The bands More Customization offers, in the order its gallery shows them, as the Mac's `CrestOrdinary.offered`.
    internal static IReadOnlyList<CrestOrdinary> Offered { get; } = [None, Pale, Fess, Bend, Chevron, Cross, Saltire, Chief];

    #endregion

    #region Variables

    public Kinds Kind { get; }
    public string Name { get; }

    /// The band's name in the gallery.
    [Localized]
    public string Title { get; }

    /// The first vocabulary that draws the band.
    public CrestVocabulary DrawnSince { get; }

    #endregion

    #region Constructors

    private CrestOrdinary(Kinds kind, string name, string title, CrestVocabulary drawnSince) {
        Kind = kind;
        Name = name;
        Title = title;
        DrawnSince = drawnSince;
    }

    #endregion

    #region Actions - Lookup

    public static CrestOrdinary? Named(string? name) => All.FirstOrDefault(ordinary => ordinary.Name == name);

    #endregion
}
