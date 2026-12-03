using CrestCore.Contracts;

namespace CrestCore.Domain;

/// The settings pages the platform offers whose title, terms or initials
/// match, once two letters are typed. Every page also matches the word
/// Settings, its section, as commands match theirs.
internal sealed class SettingsPageFinder : PaletteFinder {
    #region Static Variables

    private const string Section = "Settings";

    #endregion

    #region Actions - Linking

    /// The row that opens the settings link the text spells, titled as the
    /// palette names its page, or Settings for a link without one; null when
    /// the text is not a settings link. The row keeps the link's address,
    /// which the palette commits rather than learns.
    internal static PaletteRow? Linked(PaletteQuery query, PaletteRankingInput question) {
        if (SettingsLink.Read(query.Text) is not { } link) return null;
        string title = link.Destination is not { } destination ? Section
            : question.SettingsPages.FirstOrDefault(page => page.Name == destination.Name)?.Title ?? destination.Title;
        return PaletteRow.Of(PaletteRowKind.SettingsPage, title, Section, address: link.Address, page: link.Destination?.Name);
    }

    #endregion

    #region Actions - Finding

    internal override IEnumerable<PaletteCandidate> Find(PaletteContext context, PaletteSource source, PaletteQuery query,
        PaletteRankingInput question, bool narrowed) {
        if (query.Text.Length < 2) yield break;
        foreach (var page in question.SettingsPages) {
            if ((query.Score(page.Title, $"{Section} {page.Terms}") ?? query.Abbreviates(page.Title)) is not { } score) continue;
            var row = PaletteRow.Of(PaletteRowKind.SettingsPage, page.Title, Section, page: page.Name);
            yield return Scored(context, source, row, context.Matched(query, row, score), place: null, fallback: null);
        }
    }

    #endregion
}
