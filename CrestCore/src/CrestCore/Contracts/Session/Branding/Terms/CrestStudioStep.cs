namespace CrestCore.Contracts;

/// <summary>The parts of a crest, in the order arms are composed, as More Customization offers them, as
/// the Mac's `BrowserCrestStudioStep`.</summary>
public sealed class CrestStudioStep {
    #region Static Variables

    public static readonly CrestStudioStep Shape = new("shape", "Shape", "shield", isCrestOnly: true);
    public static readonly CrestStudioStep Field = new("field", "Field", "square.grid.2x2", isCrestOnly: true);
    public static readonly CrestStudioStep Band = new("band", "Band", "rectangle.center.inset.filled", isCrestOnly: true);
    public static readonly CrestStudioStep Emblem = new("emblem", "Emblem", "seal", isCrestOnly: false);
    public static readonly CrestStudioStep Border = new("border", "Border", "square.dashed", isCrestOnly: true);
    public static readonly CrestStudioStep Finish = new("finish", "Finish", "light.max", isCrestOnly: true);

    /// Every step, in the step bar's order.
    public static IReadOnlyList<CrestStudioStep> All { get; } = [Shape, Field, Band, Emblem, Border, Finish];

    #endregion

    #region Variables

    public string Name { get; }

    /// The step's name in the step bar or list.
    [Localized]
    public string Title { get; }

    /// The SF Symbol naming the step.
    public string Symbol { get; }

    /// Whether the step shapes only a crest, so a plain icon has no use for it.
    public bool IsCrestOnly { get; }

    #endregion

    #region Constructors

    private CrestStudioStep(string name, string title, string symbol, bool isCrestOnly) {
        Name = name;
        Title = title;
        Symbol = symbol;
        IsCrestOnly = isCrestOnly;
    }

    #endregion

    #region Actions - Lookup

    public static CrestStudioStep? Named(string? name) => All.FirstOrDefault(step => step.Name == name);

    #endregion
}
