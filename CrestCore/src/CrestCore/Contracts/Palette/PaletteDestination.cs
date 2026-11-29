using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Where a palette row leads, as the palette remembers a pick: a page by its
/// place key, which the same site's open tab, saved tab and history share, or
/// a folder, command, Space, settings page or scope by name.
/// <param name="Kind">The sort of destination this pick learns.</param>
/// <param name="Value">Its saved place key or name.</param>
public sealed record PaletteDestination(PaletteDestinationKind Kind, string Value) {
    #region Actions - Making

    /// The page at `url`, or null for an address the palette does not remember.
    public static PaletteDestination? Address(string? url) =>
        url is not null && PaletteMemory.Place(url) is { } place ? new(PaletteDestinationKind.Address, place) : null;

    /// The thing of `kind` named `value`.
    public static PaletteDestination Named(PaletteDestinationKind kind, string value) => new(kind, value);

    #endregion
}
