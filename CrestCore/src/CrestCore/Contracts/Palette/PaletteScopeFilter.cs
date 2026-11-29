using CrestCore.Application;

namespace CrestCore.Contracts;

/// Narrows the palette to one kind of result.
/// `Scope`: The scope the field entered.
public sealed record PaletteScopeFilter(PaletteScope Scope) : PaletteNarrowing {
    #region Actions - Ranking

    /// Applies the named scope.
    internal override PaletteSuggestions Apply(PaletteSuggestions question, SearchCatalog catalog) => question with { Scope = Scope };

    #endregion
}
