namespace CrestCore.Contracts;

#region Types

/// <summary>The ranked rows and offers for one edit.</summary>
/// <param name="Groups">The ordered result groups.</param>
/// <param name="Continuation">The inline completion, if offered.</param>
/// <param name="Tab">The moves Tab can take.</param>
/// <param name="MatchingProviders">The providers offered as chips.</param>
/// <param name="Entry">The narrowing named in the typed text, if any.</param>
/// <param name="SuggestionAddress">The address the host may ask for suggestions.</param>
/// <param name="Field">The text for the current field and narrowing.</param>
public sealed record PaletteFrame(IReadOnlyList<PaletteRankedGroup> Groups, AddressContinuation? Continuation, PaletteTabChoices Tab,
    IReadOnlyList<SearchProvider> MatchingProviders, PaletteMove? Entry, string? SuggestionAddress, PaletteFieldText Field);

/// <summary>One group in the order it ranked.</summary>
/// <param name="Section">The section the rows belong to.</param>
/// <param name="Rows">The ordered rows in the section.</param>
public sealed record PaletteRankedGroup(PaletteSection Section, IReadOnlyList<PaletteRankedRow> Rows);

/// <summary>A displayed row and the moves it offers.</summary>
/// <param name="Id">The identity of the result across answers.</param>
/// <param name="Row">The ranker’s presentation for the result.</param>
/// <param name="Primary">The default move.</param>
/// <param name="Alternates">The moves offered for other modifier masks.</param>
/// <param name="Forget">The action to forget this result when allowed.</param>
/// <param name="IsProminent">Whether the row is a primary action or top hit.</param>
/// <param name="ShowsCategory">Whether to show the kind alongside the result.</param>
public sealed record PaletteRankedRow(string Id, PaletteRow Row, PaletteKeyChoice Primary,
    IReadOnlyList<PaletteKeyChoice> Alternates, ForgetPalettePick? Forget, bool IsProminent, bool ShowsCategory);

/// <summary>A move and its opening hint for one exact key mask.</summary>
/// <param name="Modifiers">The exact modifiers for this choice.</param>
/// <param name="Opening">The opening and its hint.</param>
/// <param name="Move">The operation this choice performs.</param>
public sealed record PaletteKeyChoice(ShortcutModifiers Modifiers, PaletteOpening Opening, PaletteMove Move);

/// <summary>The moves available from Tab at the current edit.</summary>
/// <param name="WithCompletion">The move at the end of the field with a visible completion.</param>
/// <param name="WithoutCompletion">The move at the end of the field without a visible completion.</param>
/// <param name="AwayFromEnd">The move when the field cannot accept an offer.</param>
public sealed record PaletteTabChoices(PaletteMove WithCompletion, PaletteMove WithoutCompletion, PaletteMove AwayFromEnd);

/// <summary>What the field may continue matching during a local edit.</summary>
/// <param name="Completion">The existing proposal and its accepted spelling.</param>
/// <param name="FoldedThrough">The UTF-16 offset where exact matching begins.</param>
public sealed record AddressContinuation(AddressCompletion Completion, int FoldedThrough);

/// <summary>The words the field uses for its current narrowing.</summary>
/// <param name="Placeholder">The placeholder shown when the field is empty.</param>
/// <param name="LeaveSearchTitle">The tooltip of the leave-search button, when present.</param>
/// <param name="LeaveSearchLabel">The accessible name of the leave-search button, when present.</param>
public sealed record PaletteFieldText(string Placeholder, string? LeaveSearchTitle, string? LeaveSearchLabel);

/// <summary>The window and source that own a palette.</summary>
/// <param name="WindowId">The window that owns the palette.</param>
/// <param name="SpaceId">The Space the palette spoke for when it ranked.</param>
/// <param name="TabId">The source tab, when the surface has one.</param>
/// <param name="PageId">The hosted source page, when there is one.</param>
/// <param name="Surface">The surface that presents the palette.</param>
public sealed record PaletteOrigin(Guid WindowId, Guid SpaceId, Guid? TabId, Guid? PageId, PaletteSurface Surface);

/// <summary>A palette's source changed since the answer was prepared.</summary>
/// <param name="WindowId">The window that owned the answer.</param>
public sealed record PaletteSourceChanged(Guid WindowId) : Rejection;

/// <summary>The source cannot use this opening.</summary>
/// <param name="Opening">The opening the pick asked for.</param>
public sealed record PaletteOpeningUnavailable(PaletteOpening Opening) : Rejection;

#endregion
