using CrestCore.Application;

namespace CrestCore.Contracts;

/// Runs the palette normally, including recognition of typed notation.
public sealed record PaletteUnfiltered() : PaletteNarrowing {
    #region Actions - Ranking

    /// Leaves the ranker's inputs unfiltered.
    internal override PaletteSuggestions Apply(PaletteSuggestions question, SearchCatalog catalog) => question;

    #endregion
}
