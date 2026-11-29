namespace CrestCore.Contracts;

#region Types

/// The operation a row or field offer asks the host to perform.
[ContractUnion(HasPerformer = true)]
public abstract record PaletteMove;

/// <summary>Sends a core-owned pick and closes the palette on acceptance.</summary>
/// <param name="Commit">The concrete pick to send.</param>
public sealed record PaletteCommitMove(CommitPalettePick Commit) : PaletteMove;

/// <summary>Slides to a Space and commits at the pager handoff.</summary>
/// <param name="SpaceId">The destination Space.</param>
/// <param name="Commit">The pick to commit at the handoff.</param>
public sealed record PaletteSpaceMove(Guid SpaceId, CommitPalettePick Commit) : PaletteMove;

/// <summary>Runs a command through the window’s existing command path.</summary>
/// <param name="Command">The catalog command to run.</param>
/// <param name="Remember">The memory to send after acceptance.</param>
public sealed record PaletteCommandMove(ShortcutCommand Command, RememberPalettePick? Remember) : PaletteMove;

/// <summary>Opens a page in the host’s Settings presenter.</summary>
/// <param name="Destination">The Settings page to show.</param>
/// <param name="Remember">The memory to send after opening.</param>
public sealed record PaletteSettingsMove(SettingsDestination Destination, RememberPalettePick? Remember) : PaletteMove;

/// <summary>Copies a literal calculator answer.</summary>
/// <param name="Text">The answer to copy.</param>
public sealed record PaletteCopyMove(string Text) : PaletteMove;

/// <summary>Opens an address through a native destination.</summary>
/// <param name="Origin">The source of the navigation.</param>
/// <param name="Address">The address to open.</param>
/// <param name="Opening">The native opening to use.</param>
/// <param name="Remember">The memory to send after opening.</param>
/// <param name="HttpFallback">The validated fallback for this opening, when one was offered.</param>
public sealed record PaletteNativeOpenMove(PaletteOrigin Origin, string Address,
    PaletteOpening Opening, RememberPalettePick? Remember, string? HttpFallback) : PaletteMove;

/// <summary>Narrows the field to a search provider.</summary>
/// <param name="Provider">The provider to enter.</param>
/// <param name="Text">The text to leave in the field.</param>
/// <param name="TabHint">The hint for entering this provider.</param>
public sealed record PaletteProviderMove(SearchProvider Provider, string Text, string TabHint) : PaletteMove;

/// <summary>Narrows the field to one scope.</summary>
/// <param name="Scope">The scope to enter.</param>
/// <param name="Text">The text to leave in the field.</param>
/// <param name="AccessibleTitle">The accessible name of the scope offer.</param>
public sealed record PaletteScopeMove(PaletteScope Scope, string Text, string AccessibleTitle) : PaletteMove;

/// <summary>Accepts the continuation the field shows.</summary>
public sealed record PaletteAcceptMove() : PaletteMove;

/// <summary>Moves to the next result while keeping focus in the field.</summary>
public sealed record PaletteNextMove() : PaletteMove;

#endregion
