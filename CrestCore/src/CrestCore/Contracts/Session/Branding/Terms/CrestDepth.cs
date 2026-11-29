namespace CrestCore.Contracts;

/// How far a crest stands off the banner. Each depth that casts a shadow carries its shadow proportions and color.
public sealed class CrestDepth {
    #region Types

    /// Each platform casts each depth's shadow, so its renderer switches over the kind.
    public enum Kinds { None, Soft, Lifted, Figure }

    #endregion

    #region Static Variables

    /// Flat against the banner with no drop shadow.
    public static readonly CrestDepth None = new(kind: Kinds.None, name: "none", title: "None",
        drawnSince: CrestVocabulary.Baseline);

    /// A subtle drop shadow lifting the whole crest.
    public static readonly CrestDepth Soft = new(kind: Kinds.Soft, name: "soft", title: "Soft",
        drawnSince: CrestVocabulary.Studio,
        shadow: new(DropFraction: 0.02, BlurFraction: 0.04, Red: 0, Green: 0, Blue: 0, Opacity: 0.28, LiftsFigureOnly: false));

    /// A deeper drop shadow lifting the whole crest further off the banner.
    public static readonly CrestDepth Lifted = new(kind: Kinds.Lifted, name: "lifted", title: "Lifted",
        drawnSince: CrestVocabulary.Studio,
        shadow: new(DropFraction: 0.06, BlurFraction: 0.1, Red: 0, Green: 0, Blue: 0, Opacity: 0.36, LiftsFigureOnly: false));

    /// The figure alone lifted off a flat field, as paper cut and laid on it.
    public static readonly CrestDepth Figure = new(kind: Kinds.Figure, name: "figure", title: "Raised Figure",
        drawnSince: CrestVocabulary.Simple,
        shadow: new(DropFraction: 1.6 / 64, BlurFraction: 2.2 / 64, Red: 23, Green: 34, Blue: 56, Opacity: 0.38,
            LiftsFigureOnly: true));

    /// Every depth, in wire tag order.
    public static IReadOnlyList<CrestDepth> All { get; } = [None, Soft, Lifted, Figure];

    #endregion

    #region Variables

    /// The member case tag for this depth.
    public Kinds Kind { get; }

    /// The stored and wire name of this depth.
    public string Name { get; }

    /// The term's name in the Studio.
    [Localized]
    public string Title { get; }

    /// The first vocabulary that draws it.
    public CrestVocabulary DrawnSince { get; }

    /// The drop shadow this depth casts, or null when flat.
    public CrestShadow? Shadow { get; }

    #endregion

    #region Constructors

    private CrestDepth(Kinds kind, string name, string title, CrestVocabulary drawnSince, CrestShadow? shadow = null) {
        Kind = kind;
        Name = name;
        Title = title;
        DrawnSince = drawnSince;
        Shadow = shadow;
    }

    #endregion

    #region Actions - Lookup

    /// The depth with stored name `name`, or null if none matches.
    public static CrestDepth? Named(string? name) => All.FirstOrDefault(depth => depth.Name == name);

    #endregion
}
