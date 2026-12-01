namespace CrestCore.Contracts;

/// Shared opacity roles for custom interaction, surface and accessibility
/// states. `All` is append-only.
public sealed class DesignOpacity {
    #region Static Variables

    /// Hairline separator opacity on brand surfaces.
    public static readonly DesignOpacity BrandHairline = new(name: "brandHairline", alpha: 0.18);

    /// Insertion line drawn while dragging items in a list or grid.
    public static readonly DesignOpacity DropIndicator = new(name: "dropIndicator", alpha: 0.72);

    /// Pointer hover wash over an interactive row or control.
    public static readonly DesignOpacity Hover = new(name: "hover", alpha: 0.08);

    /// The wash of ink under a selected row or control.
    public static readonly DesignOpacity Selection = new(name: "selection", alpha: 0.13);

    /// The edge a selected row or control wears.
    public static readonly DesignOpacity SelectionBorder = new(name: "selectionBorder", alpha: 0.1);

    /// The subtle shadow beneath a selected interactive control.
    public static readonly DesignOpacity SelectionShadow = new(name: "selectionShadow", alpha: 0.08);

    /// Translucent fill for resting chrome controls.
    public static readonly DesignOpacity ChromeSurface = new(name: "chromeSurface", alpha: 0.055);

    /// Subtle hairline border around controls and cards.
    public static readonly DesignOpacity Border = new(name: "border", alpha: 0.12);

    /// How far a selected tab on dark material lifts toward white.
    public static readonly DesignOpacity DarkSelectionLift = new(name: "darkSelectionLift", alpha: 0.1);

    /// The edge a selected tab wears over a dark sidebar.
    public static readonly DesignOpacity DarkSelectionBorder = new(name: "darkSelectionBorder", alpha: 0.18);

    /// A disabled glyph, as named by the original desktop contract.
    public static readonly DesignOpacity Disabled = new(name: "disabled", alpha: 0.5);

    /// Chrome belonging to an unfocused part of the window that stays usable.
    public static readonly DesignOpacity UnfocusedChrome = new(name: "unfocusedChrome", alpha: 0.5);

    /// Shadow opacity cast by a control or paper selection surface.
    public static readonly DesignOpacity ControlShadow = new(name: "controlShadow", alpha: 0.16);

    /// A status color washed under a row or tag, beneath its own text.
    public static readonly DesignOpacity StatusFill = new(name: "statusFill", alpha: 0.18);

    public static readonly DesignOpacity DisabledControl = new(name: "disabledControl", alpha: 0.42);
    public static readonly DesignOpacity SelectedTabPaper = new(name: "selectedTabPaper", alpha: 0.8);
    public static readonly DesignOpacity SelectedPinTint = new(name: "selectedPinTint", alpha: 0.3);

    /// Dims the browsing canvas behind a modal desktop sheet.
    public static readonly DesignOpacity SheetScrim = new(name: "sheetScrim", alpha: 0.55);

    /// Every opacity token, in wire tag order.
    public static IReadOnlyList<DesignOpacity> All { get; } = [
        BrandHairline, DropIndicator, Hover, Selection, SelectionBorder, SelectionShadow, ChromeSurface, Border,
        DarkSelectionLift, DarkSelectionBorder, Disabled, UnfocusedChrome, ControlShadow, StatusFill,
        DisabledControl, SelectedTabPaper, SelectedPinTint, SheetScrim
    ];

    #endregion

    #region Variables

    /// The token's stable name.
    public string Name { get; }

    /// The opacity factor, from 0 through 1.
    public double Alpha { get; }

    #endregion

    #region Constructors

    private DesignOpacity(string name, double alpha) {
        Name = name;
        Alpha = alpha;
    }

    #endregion

    #region Actions - Lookup

    /// The opacity token named `name`, or null if none matches.
    public static DesignOpacity? Named(string? name) => All.FirstOrDefault(opacity => opacity.Name == name);

    #endregion
}
