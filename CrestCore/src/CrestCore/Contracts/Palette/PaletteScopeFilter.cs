using CrestCore.Application;

namespace CrestCore.Contracts;

/// <summary>Narrows the palette to one kind of result.</summary>
/// <param name="Scope">The scope the field entered.</param>
public sealed record PaletteScopeFilter(PaletteScope Scope) : PaletteNarrowing {
    #region Actions - Ranking

    /// Applies the named scope.
    internal override PaletteSuggestions Apply(PaletteSuggestions question, SearchCatalog catalog) => question with { Scope = Scope };

    #endregion
}
