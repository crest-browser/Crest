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

    /// The height of the address field.
    public static readonly DesignLayout AddressFieldHeight = new(name: "addressFieldHeight", points: 36);

    /// The address field's horizontal inset.
    public static readonly DesignLayout AddressFieldInset = new(name: "addressFieldInset", points: 9);

    /// The spacing between the address field's controls.
    public static readonly DesignLayout AddressFieldGap = new(name: "addressFieldGap", points: 7);

    /// The width of the outline while editing the address.
    public static readonly DesignLayout AddressEditingStroke = new(name: "addressEditingStroke", points: 0.5);

    /// The corner radius of the command palette.
    public static readonly DesignLayout PaletteRadius = new(name: "paletteRadius", points: 26);

    /// The preferred width of the command palette.
    public static readonly DesignLayout PaletteWidth = new(name: "paletteWidth", points: 720);

    /// The maximum height of the palette result list.
    public static readonly DesignLayout PaletteResultHeight = new(name: "paletteResultHeight", points: 390);

    /// The height of the palette's address and search field.
    public static readonly DesignLayout PaletteFieldHeight = new(name: "paletteFieldHeight", points: 68);

    /// The height of a palette result row.
    public static readonly DesignLayout PaletteRowHeight = new(name: "paletteRowHeight", points: 54);

    /// The spacing between palette result rows.
    public static readonly DesignLayout PaletteRowGap = new(name: "paletteRowGap", points: 6);

    /// The size of the plate behind a palette result icon.
    public static readonly DesignLayout PaletteIconPlate = new(name: "paletteIconPlate", points: 34);

    /// The inset around the palette results.
    public static readonly DesignLayout PaletteResultInset = new(name: "paletteResultInset", points: 14);

    /// The height of the strip holding palette section chips.
    public static readonly DesignLayout PaletteChipStrip = new(name: "paletteChipStrip", points: 44);

    /// The preferred width of the palette when it fits beside the address.
    public static readonly DesignLayout PaletteInlineWidth = new(name: "paletteInlineWidth", points: 440);


    /// Width of the Settings sidebar when Settings is a tab.
    public static readonly DesignLayout SettingsSidebarWidth = new(name: "settingsSidebarWidth", points: 224);

    /// Width of the grouped form column inside Settings.
    public static readonly DesignLayout SettingsFormWidth = new(name: "settingsFormWidth", points: 640);

    /// Minimum inset on either side of the Settings form.
    public static readonly DesignLayout SettingsFormInset = new(name: "settingsFormInset", points: 12);

    /// Height of the compact Settings page identity.
    public static readonly DesignLayout SettingsHeaderHeight = new(name: "settingsHeaderHeight", points: 52);

    /// Size of the app icon in the Settings build summary.
    public static readonly DesignLayout SettingsBuildIcon = new(name: "settingsBuildIcon", points: 40);

    /// Height of the inline Look and Feel window crop.
    public static readonly DesignLayout SettingsPreviewHeight = new(name: "settingsPreviewHeight", points: 300);

    /// Least page width beside the sidebar in the Look and Feel crop.
    public static readonly DesignLayout SettingsPreviewPageMinimum = new(name: "settingsPreviewPageMinimum", points: 72);

    /// Natural width of the desktop sidebar.
    public static readonly DesignLayout SidebarIdealWidth = new(name: "sidebarIdealWidth", points: 289);

    /// Minimum Mac Setup window width and the desktop breakpoint for showing its preview.
    public static readonly DesignLayout SetupRoomMinimumWidth = new(name: "setupRoomMinimumWidth", points: 1120);

    /// Minimum width of the Setup panel beside the preview.
    public static readonly DesignLayout SetupPanelMinimumWidth = new(name: "setupPanelMinimumWidth", points: 380);

    /// Maximum width of the Setup panel beside the preview.
    public static readonly DesignLayout SetupPanelMaximumWidth = new(name: "setupPanelMaximumWidth", points: 440);

    /// Paper room inset surrounding the Setup preview.
    public static readonly DesignLayout SetupPreviewInset = new(name: "setupPreviewInset", points: 44);

    /// Size of the mark on the Setup welcome sheet.
    public static readonly DesignLayout SetupWelcomeMark = new(name: "setupWelcomeMark", points: 76);

    /// Every layout token, in wire tag order.
    public static IReadOnlyList<DesignLayout> All { get; } = [
        Hairline, FocusRing, PinnedAccentBorderWidth, SidebarRowHeight, TabPreviewWidth, SiteControlsWidth, MenuRowHeight,
        AddressFieldHeight, AddressFieldInset, AddressFieldGap, AddressEditingStroke, PaletteRadius, PaletteWidth,
        PaletteResultHeight, PaletteFieldHeight, PaletteRowHeight, PaletteRowGap, PaletteIconPlate, PaletteResultInset,
        PaletteChipStrip, PaletteInlineWidth, SettingsSidebarWidth, SettingsFormWidth, SettingsFormInset,
        SettingsHeaderHeight, SettingsBuildIcon, SettingsPreviewHeight, SettingsPreviewPageMinimum, SidebarIdealWidth,
        SetupRoomMinimumWidth, SetupPanelMinimumWidth, SetupPanelMaximumWidth, SetupPreviewInset, SetupWelcomeMark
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
