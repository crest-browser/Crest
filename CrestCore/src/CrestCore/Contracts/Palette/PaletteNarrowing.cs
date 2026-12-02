using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// The filter the palette currently applies to typed text.
[ContractUnion]
public abstract record PaletteNarrowing {
    #region Abstract Methods

    /// Applies this filter to the shared ranker's inputs.
    internal abstract PaletteRankingInput Apply(PaletteRankingInput question, SearchCatalog catalog);

    #endregion
}
