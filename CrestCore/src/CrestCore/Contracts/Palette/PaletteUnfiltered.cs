using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Runs the palette normally, including recognition of typed notation.
public sealed record PaletteUnfiltered() : PaletteNarrowing {
    #region Actions - Ranking

    /// Leaves the ranker's inputs unfiltered.
    internal override PaletteRankingInput Apply(PaletteRankingInput question, SearchCatalog catalog) => question;

    #endregion
}
