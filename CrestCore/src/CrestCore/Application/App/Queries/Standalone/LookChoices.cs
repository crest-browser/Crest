using CrestCore.Application;

namespace CrestCore.Contracts;

/// Everything the appearance editor and Crest Studio show for `Look`: which
/// house, palette, finish and sidebar pattern it wears, its starting look and
/// the figure its crest draws, whether its crest follows the Space's colors,
/// whether its sidebar draws a pattern, each crest layer's swatch and
/// captions, the parts each Crest Studio gallery offers and what each step has
/// chosen. The galleries of `Step`, the step Crest Studio shows, come with every
/// tile painted, so a page that shows none leaves it null. It reads no state, so
/// a host may ask it without an app.
public sealed record LookChoices(SpaceBranding Look, CrestStudioStep? Step = null) : StandaloneQuery<LookChoicesAnswer> {
    #region Actions - Answering

    internal override LookChoicesAnswer Answer(StandaloneContext context) {
        var crest = Look.Crest;
        var starting = Look.StartingLook();
        return new(
            SpaceHouse.All.FirstOrDefault(house => house.IsWorn(Look)),
            SpacePalette.All.FirstOrDefault(palette => palette.IsWorn(Look)),
            CrestFinishChoice.WornBy(crest),
            starting,
            Look.CrestFollowsSpace,
            Look.ShowsPattern,
            [.. CrestLayer.All.Select(layer => layer.Paint(Look))],
            WornPattern: Look.WornPattern,
            Shapes: CrestPart.Kept(CrestBackplate.Offered, crest.Backplate),
            Fields: CrestPart.Kept(CrestFieldDivision.Offered, crest.FieldDivision),
            Bands: CrestPart.Kept(CrestOrdinary.Offered, crest.Ordinary),
            Borders: CrestPart.Kept(CrestTrim.Offered, crest.Trim),
            Arrangements: CrestPart.Kept(CrestChargeLayout.Offered, crest.ChargeLayout),
            StartingCharge: starting?.Crest.ResolvedCharge,
            Steps: [.. CrestStudioStep.All.Select(step => new CrestStepSummary(step, step.Summary(Look)))],
            Galleries: [.. (Step?.Parts ?? []).Select(part => part.Gallery(Look))]);
    }

    #endregion
}
