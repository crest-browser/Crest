namespace CrestCore.Contracts;

/// Shared display typography measures for Crest-authored flows. Font family
/// stacks stay platform-owned. `All` is append-only.
public sealed class DesignTypography {
    #region Static Variables

    /// The display face's heavy weight axis value.
    public const int DisplayWeight = 800;

    /// Title of a single page or pane inside a Crest-authored flow.
    public static readonly DesignTypography DisplayPage = new(name: "displayPage", size: 24, weight: DisplayWeight);

    /// Heading that opens a group of rows inside a pane.
    public static readonly DesignTypography DisplaySection = new(name: "displaySection", size: 17, weight: DisplayWeight);

    /// Every shared typography role, in wire tag order.
    public static IReadOnlyList<DesignTypography> All { get; } = [DisplayPage, DisplaySection];

    #endregion

    #region Variables

    /// The token's stable name.
    public string Name { get; }

    /// The role's base size, in points (CSS pixels on the desktop interface).
    public double Size { get; }

    /// The role's weight axis value.
    public int Weight { get; }

    #endregion

    #region Constructors

    private DesignTypography(string name, double size, int weight) {
        Name = name;
        Size = size;
        Weight = weight;
    }

    #endregion

    #region Actions - Lookup

    /// The typography role named `name`, or null if none matches.
    public static DesignTypography? Named(string? name) => All.FirstOrDefault(role => role.Name == name);

    #endregion
}
