using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// <summary>The filter's provider is no longer offered.</summary>
/// <param name="Name">The catalog name of the provider.</param>
public sealed record PaletteProviderUnavailable(string Name) : Rejection;

#endregion

/// <summary>Narrows the palette to a provider it offers.</summary>
/// <param name="Name">The catalog name of the provider to enter.</param>
public sealed record PaletteProviderFilter(string Name) : PaletteNarrowing {
    #region Actions - Ranking

    /// Resolves the provider through the current offered catalog.
    internal override PaletteSuggestions Apply(PaletteSuggestions question, SearchCatalog catalog) {
        var provider = catalog.Named(Name);
        if (provider is null || !catalog.IsEnabled(provider)) throw new Rejected(new PaletteProviderUnavailable(Name));
        return question with { Provider = provider };
    }

    #endregion
}
