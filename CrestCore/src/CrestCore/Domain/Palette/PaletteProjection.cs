using CrestCore.Contracts;

namespace CrestCore.Domain;

/// Binds ranked rows and offers to the origin and text from which the palette answered.
internal sealed class PaletteProjection(PaletteOrigin origin, DevicePlatform platform, PaletteContext context, string text) {
    #region Variables

    /// Occurrences of each subject across the ordered answer.
    private readonly Dictionary<string, int> occurrences = new(StringComparer.Ordinal);

    private readonly bool containsPassword = AddressResolution.ContainsPassword(text);

    /// The row the address field can open before it reveals the list.
    internal int? LocationIndex { get; private set; }

    #endregion

    #region Actions - Rows

    /// Projects keyboard destinations with the rows so stepping needs no further round trip.
    internal IReadOnlyList<PaletteRankedGroup> Groups(IReadOnlyList<PaletteGroup> groups) {
        int count = groups.Sum(group => group.Rows.Count);
        if (count == 0) return [];
        int previousSection = count - groups[^1].Rows.Count;
        int first = 0;
        var ranked = new List<PaletteRankedGroup>(groups.Count);
        foreach (var group in groups) {
            int nextSection = (first + group.Rows.Count) % count;
            ranked.Add(new(group.Section, [.. group.Rows.Select((row, offset) =>
                Row(group.Section, row, first + offset, count, previousSection, nextSection))]));
            previousSection = first;
            first += group.Rows.Count;
        }
        return ranked;
    }

    /// Gives a row its key choices, identity, and any forget operation.
    private PaletteRankedRow Row(PaletteSection section, PaletteRow row, int index, int count, int previousSection, int nextSection) {
        var destination = context.Destination(row);
        var (primary, alternates) = row.Kind.Activation.Project(this, row, Memory(row, destination));
        var forget = index == 0 ? null : Forget(row, destination);
        bool prominent = row.Kind.IsPrimary || section == PaletteSection.TopHit;
        string? editableAddress = row.Kind.EditableAddress(row, context, text);
        if (row.Kind.OpensWhileHidden) LocationIndex ??= index;
        return new(Id(row), index, (index + count - 1) % count, (index + 1) % count, previousSection, nextSection,
            row, primary, alternates, forget, prominent, section == PaletteSection.Results, editableAddress);
    }

    /// A stable key based on the result's subject, with an occurrence for duplicate subjects.
    private string Id(PaletteRow row) {
        string subject = row.Kind.Subject(row);
        string key = $"{row.Kind.Name}:{subject.Length}:{subject}";
        int occurrence = occurrences.GetValueOrDefault(key);
        occurrences[key] = occurrence + 1;
        return $"{key}:{occurrence}";
    }

    /// Builds a memory intent using the same destination the ranker scored.
    private RememberPalettePick? Memory(PaletteRow row, PaletteDestination? destination) {
        if (destination is null || context.Space is null || context.IsPrivate || containsPassword) return null;
        string? address = destination.Kind == PaletteDestinationKind.Address
            ? row.Address ?? (row.TabId is { } id ? context.Tabs?.TabAddress(id) : null)
            : null;
        return new(origin, text, destination, address);
    }

    /// Offers removal for history or a learned match when the source permits it.
    private ForgetPalettePick? Forget(PaletteRow row, PaletteDestination? destination) {
        if (context.Space is null || context.IsPrivate) return null;
        string? history = row.Kind.ForgetsFromHistory ? row.Address : null;
        return history is not null || row.Reason == PaletteReason.Learned && destination is not null
            ? new(origin, destination, history) : null;
    }

    #endregion

    #region Actions - Moves

    /// Binds a core target to the current palette edit.
    private CommitPalettePick Commit(PalettePickTarget target, RememberPalettePick? remember) =>
        new(origin, text, target, PaletteOpening.Here, remember);

    /// Gives an address every eligible opening, each with its own concrete move.
    internal (PaletteKeyChoice Primary, IReadOnlyList<PaletteKeyChoice> Alternates) Open(PaletteRow row, RememberPalettePick? remember) {
        var target = new PaletteAddressTarget(row.Address!, row.HttpFallback);
        var pick = Commit(target, remember);
        IReadOnlyList<PaletteKeyChoice> alternates = context.Space is not null
            ? [.. PaletteOpening.All.Where(opening => opening.IsAlternate(platform, origin)).Select(opening => opening.Choice(pick, target))]
            : [];
        return (PaletteOpening.Here.Choice(pick, target), alternates);
    }

    /// Binds a command move to the memory the host sends after executing it.
    internal PaletteCommandMove Command(PaletteRow row, RememberPalettePick? remember) => new(row.Command!, remember);

    /// Names the same Settings destination the catalog supplied.
    internal PaletteSettingsMove Settings(PaletteRow row, RememberPalettePick? remember) =>
        new(SettingsDestination.Named(row.SettingsPage)!, remember);

    private bool HandsOff => origin.Surface.OpensNatively && platform.Palette.HandsOffSelections;

    internal PaletteMove Tab(PaletteRow row, RememberPalettePick? remember) {
        var id = row.TabId!.Value;
        return HandsOff ? new PaletteNativeTabMove(origin, id, remember)
            : new PaletteCommitMove(Commit(new PaletteTabTarget(id), remember));
    }

    internal PaletteMove Archive(PaletteRow row, RememberPalettePick? remember) {
        var id = row.SubjectId!.Value;
        return HandsOff ? new PaletteNativeArchiveMove(origin, id, remember)
            : new PaletteCommitMove(Commit(new PaletteArchiveTarget(id), remember));
    }

    internal PaletteMove Space(PaletteRow row, RememberPalettePick? remember) {
        var id = row.SubjectId!.Value;
        return HandsOff ? new PaletteNativeSpaceMove(origin, id, remember)
            : new PaletteSpaceMove(id, Commit(new PaletteSpaceTarget(id), remember));
    }

    /// Asks the host to confirm an external application handoff.
    internal PaletteOpenExternalMove External(PaletteRow row) => new(origin, row.Address!);

    /// Wraps a move whose activation offers no modifiers.
    internal static (PaletteKeyChoice Primary, IReadOnlyList<PaletteKeyChoice> Alternates) Primary(PaletteMove move) =>
        (new(ShortcutModifiers.None, PaletteOpening.Here, move), []);

    /// Offers a matching provider as a chip that clears the field and narrows the search.
    internal static PaletteProviderChip Chip(SearchProvider provider) =>
        new(provider, provider.Kind.RowTitle(provider.Title), Enter(provider));

    /// The provider's filter and the field that immediately reflects it.
    internal static PaletteNarrowMove Enter(SearchProvider provider) {
        string title = provider.Kind.RowTitle(provider.Title);
        string leave = $"Stop searching {provider.Title}";
        return new(new PaletteProviderFilter(provider.Name), provider, null, $"Press Tab to {title}", $"{title}…", leave, leave);
    }

    /// The scope's filter and the field that immediately reflects it.
    internal static PaletteNarrowMove Enter(PaletteScope scope) =>
        new(new PaletteScopeFilter(scope), null, scope, $"Search {scope.Title}", $"Search {scope.Title}…",
            PaletteLabel.ShowAllResults.Text, $"Stop searching {scope.Title}");

    #endregion
}
