namespace CrestCore.Contracts;

/// Baseline symbol measures for desktop chrome. Individual controls can
/// choose a role or scale it with the surface they live on.
public sealed class DesignGlyph {
    #region Static Variables

    public static readonly DesignGlyph Toolbar = new("toolbar", 15, 400);
    public static readonly DesignGlyph Row = new("row", 13, 400);
    public static readonly DesignGlyph Menu = new("menu", 14, 400);
    public static readonly DesignGlyph Badge = new("badge", 10, 600);
    public static readonly DesignGlyph CompactControl = new("compactControl", 13, 600);

    public static readonly DesignGlyph MenuAccessory = new("menuAccessory", 12, 600);

    public static IReadOnlyList<DesignGlyph> All { get; } = [Toolbar, Row, Menu, Badge, CompactControl, MenuAccessory];

    #endregion

    #region Variables

    public string Name { get; }
    public double Size { get; }
    public int Weight { get; }

    #endregion

    #region Constructors

    private DesignGlyph(string name, double size, int weight) {
        Name = name;
        Size = size;
        Weight = weight;
    }

    #endregion
}
