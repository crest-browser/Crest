namespace CrestCore.Contracts;

/// Cross-feature layout geometry shared by desktop chrome. `All` is
/// append-only.
public sealed class DesignLayout {
    #region Static Variables

    /// Standard one-point divider or hairline stroke width.
    public static readonly DesignLayout Hairline = new(name: "hairline", points: 1);

    /// Focus ring stroke width around keyboard-focused controls.
    public static readonly DesignLayout FocusRing = new(name: "focusRing", points: 3);

    /// Accent border width around a pinned tab tile.
    public static readonly DesignLayout PinnedAccentBorderWidth = new(name: "pinnedAccentBorderWidth", points: 2);

    /// Standard desktop sidebar row height (Mac and Windows).
    public static readonly DesignLayout SidebarRowHeight = new(name: "sidebarRowHeight", points: 40);

    /// Every layout token, in wire tag order.
    public static IReadOnlyList<DesignLayout> All { get; } = [Hairline, FocusRing, PinnedAccentBorderWidth, SidebarRowHeight];

    #endregion

    #region Variables

    /// The token's stable name.
    public string Name { get; }

    /// The layout measure, in points (CSS pixels on the desktop interface).
    public double Points { get; }

    #endregion

    #region Constructors

    private DesignLayout(string name, double points) {
        Name = name;
        Points = points;
    }

    #endregion

    #region Actions - Lookup

    /// The layout token named `name`, or null if none matches.
    public static DesignLayout? Named(string? name) => All.FirstOrDefault(layout => layout.Name == name);

    #endregion
}
