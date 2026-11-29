using CrestCore.Application;

namespace CrestCore.Contracts;

/// Everything the appearance editor and Crest Studio show for `Look`: which
/// house, palette, finish and sidebar pattern it wears, its starting look and
/// the figure its crest draws, whether its crest follows the Space's colors,
/// whether its sidebar draws a pattern, each crest layer's swatch and
/// captions, and the parts each Crest Studio gallery offers. It reads no
/// state, so a host may ask it without an app.
public sealed record LookChoices(SpaceBranding Look) : StandaloneQuery<LookChoicesAnswer> {
    #region Actions - Answering

    internal override LookChoicesAnswer Answer(StandaloneContext context) {
        var crest = Look.Crest;
        var starting = Look.StartingLook();
        return new(
            SpaceHouse.All.FirstOrDefault(house => house.IsWorn(Look)),
            SpacePalette.All.FirstOrDefault(palette => palette.IsWorn(Look)),
            CrestFinishChoice.All.FirstOrDefault(choice => choice.IsWorn(crest)),
            starting,
            Look.CrestFollowsSpace,
            Look.ShowsPattern,
            [.. CrestLayer.All.Select(layer => layer.Paint(Look))],
            WornPattern: Look.WornPattern,
            Shapes: Kept(CrestBackplate.Offered, crest.Backplate),
            Fields: Kept(CrestFieldDivision.Offered, crest.FieldDivision),
            Bands: Kept(CrestOrdinary.Offered, crest.Ordinary),
            Borders: Kept(CrestTrim.Offered, crest.Trim),
            Arrangements: Kept(CrestChargeLayout.Offered, crest.ChargeLayout),
            StartingCharge: starting?.Crest.ResolvedCharge);
    }

    /// The parts a gallery `offered`, and then `worn` where it is none of them, since a crest that already
    /// wears another keeps it, as the Mac's More Customization does.
    private static IReadOnlyList<TPart> Kept<TPart>(IReadOnlyList<TPart> offered, TPart worn) =>
        offered.Contains(worn) ? offered : [.. offered, worn];

    #endregion
}
