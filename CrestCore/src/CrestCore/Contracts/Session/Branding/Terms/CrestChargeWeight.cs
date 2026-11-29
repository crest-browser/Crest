namespace CrestCore.Contracts;

/// The stroke weight of a crest's figure. Each member carries its typographic font weight and icon stroke width.
public sealed class CrestChargeWeight {
    #region Types

    /// Each platform maps each weight to its own font weight, so its renderer switches over the kind.
    public enum Kinds { Light, Regular, Bold }

    #endregion

    #region Static Variables

    /// A medium typographic weight for lighter marks.
    public static readonly CrestChargeWeight Light = new(kind: Kinds.Light, name: "light", title: "Light",
        drawnSince: CrestVocabulary.Studio, fontWeight: 500, strokeWidth: 1.75);

    /// A semibold typographic weight.
    public static readonly CrestChargeWeight Regular = new(kind: Kinds.Regular, name: "regular", title: "Regular",
        drawnSince: CrestVocabulary.Studio, fontWeight: 600, strokeWidth: 2.1);

    /// A bold typographic weight, the default for heraldic crests.
    public static readonly CrestChargeWeight Bold = new(kind: Kinds.Bold, name: "bold", title: "Bold",
        drawnSince: CrestVocabulary.Baseline, fontWeight: 700, strokeWidth: 2.5);

    /// Every charge weight, in wire tag order.
    public static IReadOnlyList<CrestChargeWeight> All { get; } = [Light, Regular, Bold];

    #endregion

    #region Variables

    /// The member case tag for this charge weight.
    public Kinds Kind { get; }

    /// The stored and wire name of this charge weight.
    public string Name { get; }

    /// The term's name in the Studio.
    [Localized]
    public string Title { get; }

    /// The first vocabulary that draws it.
    public CrestVocabulary DrawnSince { get; }

    /// The numeric typographic font weight (500, 600, or 700).
    public int FontWeight { get; }

    /// The stroke width for vector symbol icons drawn at this weight.
    public double StrokeWidth { get; }

    #endregion

    #region Constructors

    private CrestChargeWeight(Kinds kind, string name, string title, CrestVocabulary drawnSince, int fontWeight, double strokeWidth) {
        Kind = kind;
        Name = name;
        Title = title;
        DrawnSince = drawnSince;
        FontWeight = fontWeight;
        StrokeWidth = strokeWidth;
    }

    #endregion

    #region Actions - Lookup

    /// The charge weight with stored name `name`, or null if none matches.
    public static CrestChargeWeight? Named(string? name) => All.FirstOrDefault(chargeWeight => chargeWeight.Name == name);

    #endregion
}
