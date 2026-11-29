using CrestCore.Application;

namespace CrestCore.Contracts;

/// Everything the appearance editor and Crest Studio show for `Look`: which
/// house, palette and finish it wears, its starting look, whether its crest
/// follows the Space's colors, whether its sidebar draws a pattern, and each
/// crest layer's swatch and captions. It reads no state, so a host may ask it
/// without an app.
public sealed record LookChoices(SpaceBranding Look) : StandaloneQuery<LookChoicesAnswer> {
    #region Actions - Answering

    internal override LookChoicesAnswer Answer(StandaloneContext context) => new(
        SpaceHouse.All.FirstOrDefault(house => house.IsWorn(Look)),
        SpacePalette.All.FirstOrDefault(palette => palette.IsWorn(Look)),
        CrestFinishChoice.All.FirstOrDefault(choice => choice.IsWorn(Look.Crest)),
        Look.StartingLook(),
        Look.CrestFollowsSpace,
        Look.ShowsPattern,
        [.. CrestLayer.All.Select(layer => layer.Paint(Look))]);

    #endregion
}
