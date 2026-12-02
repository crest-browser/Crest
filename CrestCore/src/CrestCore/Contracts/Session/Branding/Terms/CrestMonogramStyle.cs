namespace CrestCore.Contracts;

/// The letterforms of a monogram charge. Platforms resolve each style to its typeface through the generated visitor.
[HasVisitor]
public sealed class CrestMonogramStyle {
    #region Types

    /// Each platform chooses each style's typeface, so its renderer switches over the kind.
    public enum Kinds { Serif, Sans }

    #endregion

    #region Static Variables

    /// Traditional serif letterforms.
    public static readonly CrestMonogramStyle Serif = new(kind: Kinds.Serif, name: "serif", title: "Serif",
        drawnSince: CrestVocabulary.Studio);

    /// Clean sans-serif letterforms.
    public static readonly CrestMonogramStyle Sans = new(kind: Kinds.Sans, name: "sans", title: "Sans",
        drawnSince: CrestVocabulary.Studio);

    /// Every monogram style, in wire tag order.
    public static IReadOnlyList<CrestMonogramStyle> All { get; } = [Serif, Sans];

    #endregion

    #region Variables

    /// The member case tag for this monogram style.
    public Kinds Kind { get; }

    /// The stored and wire name of this monogram style.
    public string Name { get; }

    /// The term's name in the Studio.
    [Localized]
    public string Title { get; }

    /// The first vocabulary that draws it.
    public CrestVocabulary DrawnSince { get; }

    #endregion

    #region Constructors

    private CrestMonogramStyle(Kinds kind, string name, string title, CrestVocabulary drawnSince) {
        Kind = kind;
        Name = name;
        Title = title;
        DrawnSince = drawnSince;
    }

    #endregion

    #region Actions - Lookup

    /// The monogram style with stored name `name`, or null if none matches.
    public static CrestMonogramStyle? Named(string? name) => All.FirstOrDefault(monogramStyle => monogramStyle.Name == name);

    #endregion
}
