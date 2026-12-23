using CrestCore.Contracts;

namespace CrestCore.Domain;

/// The captured inputs to palette ranking, after applying its surface and narrowing.
internal sealed record PaletteRankingInput(string Text, IReadOnlyList<PaletteCommand> Commands,
    IReadOnlyList<PaletteSettingsPage> SettingsPages, IReadOnlyList<string> Remote, SearchProvider? Provider,
    PaletteScope? Scope, bool AllowsCompletion, string? Pasteboard, string? ExternalApplicationName = null);

/// Command text authorized by the core's catalog and the window's availability.
internal sealed record PaletteCommand(BrowserCommand Command, string Title, string SectionTitle, string? ExtraTerms = null) {
    #region Constructors

    /// The command under the names its catalog gives it.
    public PaletteCommand(BrowserCommand command) : this(command, command.Title, command.Section.Title) { }

    #endregion

    #region Actions - Naming

    /// The command under `alias`'s names, still found by its own, or as it is
    /// without one.
    public PaletteCommand Named(PaletteCommandAlias? alias) => alias is null
        ? this : this with { Title = alias.Title, SectionTitle = alias.SectionTitle, ExtraTerms = $"{Title} {SectionTitle}" };

    #endregion

    #region Actions - Matching

    /// How well `query` names the command, by its title, or for less by its
    /// section, its other names and the terms it is known by where
    /// `searchesTerms`, or else by its title's initials; null when it doesn't,
    /// and zero before anything is typed.
    public int? Score(PaletteQuery query, bool searchesTerms) {
        if (query.IsEmpty) return 0;
        string terms = string.Join(' ', new[] { SectionTitle, searchesTerms ? Command.SearchTerms : null, ExtraTerms }.OfType<string>());
        return query.Score(Title, terms) ?? query.Abbreviates(Title);
    }

    #endregion
}

/// Settings text authorized by the core's catalog.
internal sealed record PaletteSettingsPage(string Name, string Title, string Terms);
