namespace CrestCore.Contracts;

#region Types

/// The ranked rows and offers for one edit.
/// `Groups`: The ordered result groups.
/// `Continuation`: The inline completion, if offered.
/// `Tab`: The moves Tab can take.
/// `ProviderChips`: The provider chips offered above the results.
/// `Search`: The provider or scope the answer searches, if narrowed.
/// `EnteredText`: The text left in the field when typed notation entered a search.
/// `SuggestionAddress`: The address the host may ask for suggestions.
/// `LocationIndex`: The only row Return may run while the list is hidden.
public sealed record PaletteFrame(IReadOnlyList<PaletteRankedGroup> Groups, AddressContinuation? Continuation, PaletteTabChoices Tab,
    IReadOnlyList<PaletteProviderChip> ProviderChips, PaletteNarrowMove? Search, string? EnteredText, string? SuggestionAddress,
    int? LocationIndex);

/// A search provider the typed text matches, offered as a chip above the results.
/// `Provider`: The provider whose shortcut and icon the chip displays.
/// `Title`: The action's tooltip and accessible name.
/// `Enter`: The move pressing the chip performs.
public sealed record PaletteProviderChip(SearchProvider Provider, string Title, PaletteNarrowMove Enter);

/// One group in the order it ranked.
/// `Section`: The section the rows belong to.
/// `Rows`: The ordered rows in the section.
public sealed record PaletteRankedGroup(PaletteSection Section, IReadOnlyList<PaletteRankedRow> Rows);

/// A displayed row and the moves it offers.
/// `Id`: The identity of the result across answers.
/// `Index`: The row's position among all visible results.
/// `Previous`: The row one step back, wrapping at the start.
/// `Next`: The row one step ahead, wrapping at the end.
/// `PreviousSection`: The first row of the preceding section.
/// `NextSection`: The first row of the following section.
/// `Row`: The ranker’s presentation for the result.
/// `Primary`: The default move.
/// `Alternates`: The moves offered for other modifier masks.
/// `Forget`: The action to forget this result when allowed.
/// `IsProminent`: Whether the row is a primary action or top hit.
/// `ShowsCategory`: Whether to show the kind alongside the result.
/// `EditableAddress`: The full page address to fill for editing, when it differs from the field.
public sealed record PaletteRankedRow(string Id, int Index, int Previous, int Next, int PreviousSection, int NextSection,
    PaletteRow Row, PaletteKeyChoice Primary, IReadOnlyList<PaletteKeyChoice> Alternates, ForgetPalettePick? Forget,
    bool IsProminent, bool ShowsCategory, string? EditableAddress = null);

/// A move and its opening hint for one exact key mask.
/// `Modifiers`: The exact modifiers for this choice.
/// `Opening`: The opening and its hint.
/// `Move`: The operation this choice performs.
public sealed record PaletteKeyChoice(ShortcutModifiers Modifiers, PaletteOpening Opening, PaletteMove Move);

/// The moves available from Tab at the current edit.
/// `WithCompletion`: The move at the end of the field with a visible completion.
/// `WithoutCompletion`: The move at the end of the field without a visible completion.
/// `AwayFromEnd`: The move when the field cannot accept an offer.
public sealed record PaletteTabChoices(PaletteMove WithCompletion, PaletteMove WithoutCompletion, PaletteMove AwayFromEnd);

/// What the field may continue matching during a local edit.
/// `Completion`: The existing proposal and its accepted spelling.
/// `FoldedThrough`: The UTF-16 offset where exact matching begins.
public sealed record AddressContinuation(AddressCompletion Completion, int FoldedThrough);

/// The window and source that own a palette.
/// `WindowId`: The window that owns the palette.
/// `SpaceId`: The Space the palette spoke for when it ranked.
/// `TabId`: The source tab, when the surface has one.
/// `PageId`: The hosted source page, when there is one.
/// `Surface`: The surface that presents the palette.
public sealed record PaletteOrigin(Guid WindowId, Guid SpaceId, Guid? TabId, Guid? PageId, PaletteSurface Surface);

/// A palette's source changed since the answer was prepared.
/// `WindowId`: The window that owned the answer.
public sealed record PaletteSourceChanged(Guid WindowId) : Rejection;

/// The source cannot use this opening.
/// `Opening`: The opening the pick asked for.
public sealed record PaletteOpeningUnavailable(PaletteOpening Opening) : Rejection;

#endregion
