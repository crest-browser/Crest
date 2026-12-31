using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// A choice, a website or the text just typed and the filter it would add.
public sealed record LibraryFilterOption(LibraryChip Chip, string Symbol, bool Applied, bool Typed);

#endregion

/// What the filter editor offers for one field. Only the website field
/// searches the Space. It sends back matching hosts, never the entire list
/// of records, and suppresses the typed row when it repeats a suggestion.
[RefreshedBy(typeof(ArchiveChanged), typeof(DownloadUpdated), typeof(DownloadsRemoved), typeof(HistoryChanged),
    typeof(LibraryDraftChanged), typeof(MenuReplied), typeof(WindowChanged), typeof(WindowClosed),
    typeof(SpaceLockChanged), typeof(SpaceSettingsChanged), typeof(SpacesChanged), typeof(WorkspaceChanged),
    typeof(WorkspaceClosed), typeof(WorkspaceOpened))]
public sealed record LibraryFilterOptions(Guid WorkspaceId, Guid SpaceId, UtilitySurface Surface,
    LibraryField Field, string Text, bool Excluded, LibraryVisit? Visit, int? WebsiteLimit = null)
    : Query<IReadOnlyList<LibraryFilterOption>> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override IReadOnlyList<LibraryFilterOption> Answer(CrestApp app) {
        if (!Surface.Fields.Contains(Field)) return [];
        var draft = Visit?.Shown(app.Device, WorkspaceId, SpaceId, Surface);
        if (Visit is not null && draft is null) return [];

        LibraryFilterOption Option(LibraryChip chip) => new(chip, chip.Choice?.Symbol ?? Field.Symbol,
            draft?.Chips.Any(old => old.Excluded == chip.Excluded && Field.SameValue(old, chip)) == true, Typed: false);

        if (!Field.AcceptsText) {
            return [.. Field.Choices.Select(choice => Option(new(Field, choice, "", Excluded && !Field.OffersRange, null, null)))];
        }

        var typed = Field.Typed(Text, Excluded);
        var options = new List<LibraryFilterOption>();
        if (Field.SuggestsHosts) {
            if (UtilityListContext.Read(app, WorkspaceId, SpaceId, Surface) is not { } context) return [];
            var hosts = Surface.Websites(context).OfType<string>()
                .Where(host => typed is null || UtilityEntry.ContainsFolded(host, typed.Value))
                .Distinct(StringComparer.OrdinalIgnoreCase).Order(StringComparer.OrdinalIgnoreCase);
            foreach (var host in hosts.Take(WebsiteLimit ?? int.MaxValue)) {
                options.Add(Option(new(Field, null, host, Excluded, null, null)));
            }
        }
        if (typed is not null && !options.Any(option => Field.SameValue(option.Chip, typed))) {
            options.Insert(0, new(typed, Field.Symbol, Applied: false, Typed: true));
        }
        return Visit is null || Visit.Current(app.Device) is not null ? options : [];
    }

    #endregion
}
