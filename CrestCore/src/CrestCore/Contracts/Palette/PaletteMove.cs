namespace CrestCore.Contracts;

#region Types

/// The operation a row or field offer asks the host to perform.
[ContractUnion(HasPerformer = true)]
public abstract record PaletteMove;

/// Sends a core-owned pick and closes the palette on acceptance.
/// `Commit`: The concrete pick to send.
public sealed record PaletteCommitMove(CommitPalettePick Commit) : PaletteMove;

/// Slides to a Space and commits at the pager handoff.
/// `SpaceId`: The destination Space.
/// `Commit`: The pick to commit at the handoff.
public sealed record PaletteSpaceMove(Guid SpaceId, CommitPalettePick Commit) : PaletteMove;

/// Runs a command through the window’s existing command path.
/// `Command`: The catalog command to run.
/// `Remember`: The memory to send after acceptance.
public sealed record PaletteCommandMove(BrowserCommand Command, RememberPalettePick? Remember) : PaletteMove;

/// Opens a page in the host’s Settings presenter.
/// `Destination`: The Settings page to show.
/// `Remember`: The memory to send after opening.
public sealed record PaletteSettingsMove(SettingsDestination Destination, RememberPalettePick? Remember) : PaletteMove;

/// Copies a literal calculator answer.
/// `Text`: The answer to copy.
public sealed record PaletteCopyMove(string Text) : PaletteMove;

/// Opens an address through a native destination.
/// `Origin`: The source of the navigation.
/// `Address`: The address to open.
/// `Opening`: The native opening to use.
/// `Remember`: The memory to send after opening.
/// `HttpFallback`: The validated fallback for this opening, when one was offered.
public sealed record PaletteNativeOpenMove(PaletteOrigin Origin, string Address,
    PaletteOpening Opening, RememberPalettePick? Remember, string? HttpFallback) : PaletteMove;

/// Enters a provider or scope and supplies the filter for subsequent edits.
/// `Narrowing`: The filter to send with each edit until the person leaves the search.
/// `Provider`: The active provider for a provider search.
/// `Scope`: The active scope for a scoped search.
/// `Hint`: The name or tooltip of the Tab offer.
/// `Placeholder`: The placeholder shown when the field is empty.
/// `LeaveSearchTitle`: The tooltip of the leave-search button.
/// `LeaveSearchLabel`: The accessible name of the leave-search button.
public sealed record PaletteNarrowMove(PaletteNarrowing Narrowing, SearchProvider? Provider, PaletteScope? Scope, string Hint,
    string Placeholder, string LeaveSearchTitle, string LeaveSearchLabel) : PaletteMove;

/// Accepts the continuation the field shows.
public sealed record PaletteAcceptMove() : PaletteMove;

/// Moves to the next result while keeping focus in the field.
public sealed record PaletteNextMove() : PaletteMove;

/// Asks the host to confirm an external application handoff.
/// `Origin`: The source of the pick.
/// `Address`: The external-scheme URL to open.
public sealed record PaletteOpenExternalMove(PaletteOrigin Origin, string Address) : PaletteMove;

/// Selects a tab through the Quick Window's browser.
public sealed record PaletteNativeTabMove(PaletteOrigin Origin, Guid TabId, RememberPalettePick? Remember) : PaletteMove;

/// Reopens an archived tab through the Quick Window's browser.
public sealed record PaletteNativeArchiveMove(PaletteOrigin Origin, Guid TabId, RememberPalettePick? Remember) : PaletteMove;

/// Switches the Quick Window's own Space.
public sealed record PaletteNativeSpaceMove(PaletteOrigin Origin, Guid SpaceId, RememberPalettePick? Remember) : PaletteMove;

#endregion
