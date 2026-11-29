namespace CrestCore.Contracts;

/// The shape a crest is drawn on.
public sealed class CrestBackplate {
    #region Types

    /// Each platform draws each shape's outline, so its renderer switches over the kind.
    public enum Kinds {
        None, Circle, Shield, FrenchShield, Diamond, Seal, Hexagon, Octagon, RoundedSquare, Oval, Banner, Badge, SoftShield,
        SoftHexagon, Ribbon
    }

    #endregion

    #region Static Variables

    public static readonly CrestBackplate None = new(kind: Kinds.None, name: "none", title: "None", drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestBackplate Circle = new(kind: Kinds.Circle, name: "circle", title: "Round",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestBackplate Shield = new(kind: Kinds.Shield, name: "shield", title: "Shield",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestBackplate FrenchShield = new(kind: Kinds.FrenchShield, name: "frenchShield", title: "French Shield",
        drawnSince: CrestVocabulary.Studio);
    public static readonly CrestBackplate Diamond = new(kind: Kinds.Diamond, name: "diamond", title: "Lozenge",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestBackplate Seal = new(kind: Kinds.Seal, name: "seal", title: "Seal",
        drawnSince: CrestVocabulary.Baseline, hasTeeth: true);
    public static readonly CrestBackplate Hexagon = new(kind: Kinds.Hexagon, name: "hexagon", title: "Hexagon",
        drawnSince: CrestVocabulary.Baseline);
    public static readonly CrestBackplate Octagon = new(kind: Kinds.Octagon, name: "octagon", title: "Octagon",
        drawnSince: CrestVocabulary.Customization);
    public static readonly CrestBackplate RoundedSquare = new(kind: Kinds.RoundedSquare, name: "roundedSquare", title: "Rounded Square",
        drawnSince: CrestVocabulary.Customization);
    public static readonly CrestBackplate Oval = new(kind: Kinds.Oval, name: "oval", title: "Oval", drawnSince: CrestVocabulary.Studio);
    public static readonly CrestBackplate Banner = new(kind: Kinds.Banner, name: "banner", title: "Banner",
        drawnSince: CrestVocabulary.Studio);
    public static readonly CrestBackplate Badge = new(kind: Kinds.Badge, name: "badge", title: "Badge", drawnSince: CrestVocabulary.Studio);
    /// A shield with rounded shoulders and a full curve down to its point.
    public static readonly CrestBackplate SoftShield = new(kind: Kinds.SoftShield, name: "softShield", title: "Soft Shield",
        drawnSince: CrestVocabulary.Simple);
    /// A hexagon standing on a point, its corners rounded.
    public static readonly CrestBackplate SoftHexagon = new(kind: Kinds.SoftHexagon, name: "softHexagon", title: "Soft Hexagon",
        drawnSince: CrestVocabulary.Simple);
    /// A ribbon hanging from rounded shoulders, notched at its foot.
    public static readonly CrestBackplate Ribbon = new(kind: Kinds.Ribbon, name: "ribbon", title: "Ribbon",
        drawnSince: CrestVocabulary.Simple);

    public static IReadOnlyList<CrestBackplate> All { get; } =
        [None, Circle, Shield, FrenchShield, Diamond, Seal, Hexagon, Octagon, RoundedSquare, Oval, Banner, Badge, SoftShield, SoftHexagon,
            Ribbon];

    /// The shapes More Customization offers, in the order its gallery shows them, as the Mac's `CrestBackplate.offered`.
    internal static IReadOnlyList<CrestBackplate> Offered { get; } = [Shield, FrenchShield, Circle, Seal, Hexagon, Octagon, Diamond, Banner];

    #endregion

    #region Variables

    public Kinds Kind { get; }
    public string Name { get; }

    /// The shape's name in the gallery.
    [Localized]
    public string Title { get; }

    /// The first vocabulary that draws the shape.
    public CrestVocabulary DrawnSince { get; }

    /// Whether the shape's edge is scalloped, and so reads the crest's seal teeth.
    public bool HasTeeth { get; }

    #endregion

    #region Constructors

    private CrestBackplate(Kinds kind, string name, string title, CrestVocabulary drawnSince, bool hasTeeth = false) {
        Kind = kind;
        Name = name;
        Title = title;
        DrawnSince = drawnSince;
        HasTeeth = hasTeeth;
    }

    #endregion

    #region Actions - Lookup

    public static CrestBackplate? Named(string? name) => All.FirstOrDefault(backplate => backplate.Name == name);

    #endregion
}
