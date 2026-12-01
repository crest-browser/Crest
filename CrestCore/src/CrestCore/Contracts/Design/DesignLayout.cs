namespace CrestCore.Contracts;

/// Cross-feature layout geometry shared by desktop chrome. `All` is
/// append-only.
public sealed class DesignLayout {
    #region Static Variables

    public const int SidebarMinimumRowHeight = 24;
    public const int SidebarPinHeight = 47;
    public const int SidebarMinimumPinHeight = 32;
    public const int SidebarPointerTarget = 28;
    public const int SidebarFaviconSize = 18;
    public const int SidebarFaviconMinimumRadius = 2;
    public const double SidebarFaviconRadiusRatio = 0.2;
    public const int SidebarLiftTileSize = 52;
    public const int SidebarLiftCardWidth = 240;
    public const int SidebarLiftCardHeight = 160;

    /// Standard one-point divider or hairline stroke width.
    public static readonly DesignLayout Hairline = new(name: "hairline", points: 1);

    /// Focus ring stroke width around keyboard-focused controls.
    public static readonly DesignLayout FocusRing = new(name: "focusRing", points: 3);

    /// Accent border width around a pinned tab tile.
    public static readonly DesignLayout PinnedAccentBorderWidth = new(name: "pinnedAccentBorderWidth", points: 2);

    /// Standard desktop sidebar row height (Mac and Windows).
    public static readonly DesignLayout SidebarRowHeight = new(name: "sidebarRowHeight", points: 40);

    /// Standard width of a hover preview beside a sidebar row.
    public static readonly DesignLayout TabPreviewWidth = new(name: "tabPreviewWidth", points: 280);

    /// Width of the desktop Site Controls popover before it meets the window edges.
    public static readonly DesignLayout SiteControlsWidth = new(name: "siteControlsWidth", points: 320);

    /// The height of an actionable row in the desktop menu presenter.
    public static readonly DesignLayout MenuRowHeight = new(name: "menuRowHeight", points: 28);

    /// Every layout token, in wire tag order.
    public static IReadOnlyList<DesignLayout> All { get; } = [
        Hairline, FocusRing, PinnedAccentBorderWidth, SidebarRowHeight, TabPreviewWidth, SiteControlsWidth, MenuRowHeight
    ];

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
