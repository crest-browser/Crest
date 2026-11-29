using CrestCore.Contracts;

namespace CrestCore.Domain;

public sealed partial class Palette {
    #region Variables

    /// Whether ranking uses the command catalog's search terms in addition to its titles.
    internal bool SearchesCommandTerms {
        init => context.SearchesCommandTerms = value;
    }

    #endregion

    #region Actions - Frame

    /// Runs the shared ranker once and projects its capped rows and field offers.
    internal PaletteFrame Frame(PaletteOrigin origin, DevicePlatform platform, PaletteSuggestions question, PaletteRemoteReply? remote) {
        var answer = Answer(question, remote);
        string text = answer.Entry?.Text ?? question.Text;
        var rows = new PaletteProjection(origin, platform, context, text);
        PaletteMove? entry = answer.Entry?.Provider is { } provider ? PaletteProjection.Enter(provider, text)
            : answer.Entry?.Scope is { } scope ? PaletteProjection.Enter(scope, text) : null;
        return new(rows.Groups(answer.Groups), Continuation(answer.Completion), TabChoices(answer),
            [.. answer.MatchingProviders.Select(PaletteProjection.Chip)],
            entry, answer.SuggestionAddress, FieldText(answer.Entry?.Provider ?? question.Provider, answer.Entry?.Scope ?? question.Scope));
    }

    /// Builds the three Tab moves using the current provider preference and the shared ranker's offers.
    private PaletteTabChoices TabChoices(PaletteAnswer answer) {
        var next = new PaletteNextMove();
        var offered = Preferences.SearchesSitesWithTab ? answer.OfferedSearch : null;
        var provider = offered is not null ? PaletteProjection.Enter(offered.Provider, "") : null;
        PaletteMove without = (PaletteMove?)provider
            ?? (answer.OfferedScope is { } scope ? PaletteProjection.Enter(scope, "") : next);
        PaletteMove with = offered?.BeatsCompletion == true ? provider! : new PaletteAcceptMove();
        return new(with, without, next);
    }

    /// Attaches the scheme and host boundary in UTF-16, as the platform editor uses it.
    private static AddressContinuation? Continuation(AddressCompletion? completion) {
        if (completion is null) return null;
        string shown = completion.Typed + completion.Suffix;
        int host = shown.StartsWith("https://", StringComparison.OrdinalIgnoreCase) ? "https://".Length
            : shown.StartsWith("http://", StringComparison.OrdinalIgnoreCase) ? "http://".Length : 0;
        int path = shown.IndexOf('/', host);
        return new(completion, path < 0 ? shown.Length : path);
    }

    /// Provides the current field's placeholder and leave-search names.
    private static PaletteFieldText FieldText(SearchProvider? provider, PaletteScope? scope) {
        if (provider is not null) {
            string leave = $"Stop searching {provider.Title}";
            return new($"{provider.Kind.RowTitle(provider.Title)}…", leave, leave);
        }
        if (scope is not null) return new($"Search {scope.Title}…", PaletteLabel.ShowAllResults.Text, $"Stop searching {scope.Title}");
        return new(PaletteLabel.Placeholder.Text, null, null);
    }

    #endregion
}
