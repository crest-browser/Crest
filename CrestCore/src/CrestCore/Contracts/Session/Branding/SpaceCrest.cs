namespace CrestCore.Contracts;

/// <summary>
/// The composition of a Space's crest. Layer color indices point into the crest's own
/// <see cref="Palette"/> when it has one, else into the Space's colors. A
/// <see cref="Charge"/> replaces the heraldic <see cref="Symbol"/> as the figure drawn.
/// <see cref="PaletteGradients"/> are the gradients each of the crest's own palette colors runs
/// on into, by index, so a crest without a palette of its own has none. Without them each
/// color is plain, which is how every build before them draws it.
/// </summary>
public sealed record SpaceCrest(
    CrestBackplate Backplate,
    CrestFieldDivision FieldDivision,
    CrestOrdinary Ordinary,
    CrestTrim Trim,
    CrestSymbol Symbol,
    CrestChargeLayout ChargeLayout,
    int BackplateColorIndex,
    int SecondaryFieldColorIndex,
    int OrdinaryColorIndex,
    int TrimColorIndex,
    int SymbolColorIndex,
    string? StartingPresetId,
    int EdgeColorIndex,
    ColorPalette? Palette,
    CrestCharge? Charge,
    double PlateScale,
    double EdgeWidth,
    int DivisionCount,
    CrestFinish Finish,
    double OrdinaryWidth,
    double TrimWeight,
    int TrimDetail,
    double ChargeScale,
    double ChargeOffset,
    CrestChargeWeight ChargeWeight,
    double SheenAngle,
    int SealTeeth,
    bool ShowsOutline,
    CrestDepth Depth,
    PaletteGradients? PaletteGradients = null) {
    #region Static Variables

    /// How many pieces a counted field division draws unless set.
    public const int DefaultDivisionCount = 4;

    /// How much detail a counted trim draws unless set.
    public const int DefaultTrimDetail = 12;

    #endregion

    #region Variables

    /// The figure this crest draws: a custom charge when one was chosen, else the heraldic symbol, as the
    /// Mac's `SpaceCrest.resolvedCharge`.
    internal CrestCharge ResolvedCharge => Charge ?? new(CrestChargeKind.Heraldic, Symbol);

    #endregion

    #region Actions - Compositions

    /// <summary>A plain-field crest with no ordinary, charged with <paramref name="figure"/>.
    /// <paramref name="layers"/> addresses, in order, the backplate, the second field, the
    /// ordinary, the trim, the figure and the edge; every other parameter is neutral.</summary>
    public static SpaceCrest PlainField(CrestBackplate backplate, CrestSymbol figure, CrestTrim trim, IReadOnlyList<int> layers,
        double trimWeight, double chargeScale) {
        ArgumentNullException.ThrowIfNull(layers);
        return new(backplate, CrestFieldDivision.Plain, CrestOrdinary.None, trim, figure, CrestChargeLayout.Single,
            BackplateColorIndex: layers[0], SecondaryFieldColorIndex: layers[1], OrdinaryColorIndex: layers[2], TrimColorIndex: layers[3],
            SymbolColorIndex: layers[4], StartingPresetId: null, EdgeColorIndex: layers[5], Palette: null, Charge: null, PlateScale: 1,
            EdgeWidth: 0, DivisionCount: DefaultDivisionCount, CrestFinish.Flat, OrdinaryWidth: 1, trimWeight,
            TrimDetail: DefaultTrimDetail, chargeScale, ChargeOffset: 0, CrestChargeWeight.Bold, SheenAngle: 45, SealTeeth: 12,
            ShowsOutline: false, CrestDepth.None);
    }

    #endregion

    #region Actions - Colors

    /// The colors this crest's layer indices point into, as the Mac's `layerColors(spaceColors:)`.
    internal IReadOnlyList<BrandColor> LayerColors(ColorPalette spaceColors) {
        ArgumentNullException.ThrowIfNull(spaceColors);
        if (Palette is { Colors.Count: > 0 } palette) return palette.Colors;
        return spaceColors.Colors.Count > 0 ? spaceColors.Colors : [SpaceBranding.DefaultColor];
    }

    /// How many colors this crest's layer indices point into, as the Mac's `layerColors(spaceColors:)`
    /// counts them: its own palette's when it keeps one with a color, else the Space's, and never fewer
    /// than one.
    internal int LayerColorCount(ColorPalette spaceColors) => LayerColors(spaceColors).Count;

    #endregion
}
