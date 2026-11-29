namespace CrestCore.Contracts;

/// <summary>The provider strings in a bounded reply.</summary>
/// <param name="Suggestions">The strings in provider order.</param>
public sealed record PaletteParsedSuggestions(IReadOnlyList<string> Suggestions);

/// <summary>Provider suggestions and the request that produced them.</summary>
/// <param name="Address">The exact address the host fetched.</param>
/// <param name="Suggestions">The parsed strings from that reply.</param>
public sealed record PaletteRemoteReply(string Address, IReadOnlyList<string> Suggestions);
