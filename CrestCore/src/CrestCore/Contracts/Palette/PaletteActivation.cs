using CrestCore.Domain;

namespace CrestCore.Contracts;

/// What activating a palette row does, which the platform performs: switch
/// to its tab, open its address, search with its provider, run its command,
/// open its settings page, show its Space, reopen its archived tab, copy its
/// answer, or narrow the palette to its scope. Each says whether
/// the palette closes once it is done and remembers the pick for what was
/// typed, and whether the keys a person holds choose where the row opens. An
/// activation travels as its index in `All`, so `All` is append-only.
public sealed class PaletteActivation {
    #region Static Variables

    /// Shows a live tab.
    public static readonly PaletteActivation SwitchesToTab = new(name: "switchesToTab", closesPalette: true,
        opensWhereKeysChoose: false, project: (projection, row, remember) =>
            PaletteProjection.Primary(new PaletteCommitMove(projection.Commit(new PaletteTabTarget(row.TabId!.Value), remember))));

    /// Opens an address.
    public static readonly PaletteActivation OpensAddress = new(name: "opensAddress", closesPalette: true,
        opensWhereKeysChoose: true, project: (projection, row, remember) =>
            projection.Open(row, remember));

    /// Opens the provider’s search address.
    public static readonly PaletteActivation Searches = new(name: "searches", closesPalette: true,
        opensWhereKeysChoose: true, project: (projection, row, remember) =>
            projection.Open(row, remember));

    /// Runs a command in the host.
    public static readonly PaletteActivation RunsCommand = new(name: "runsCommand", closesPalette: true,
        opensWhereKeysChoose: false, project: (projection, row, remember) =>
            PaletteProjection.Primary(projection.Command(row, remember)));

    /// Opens the host’s Settings destination.
    public static readonly PaletteActivation OpensSettingsPage = new(name: "opensSettingsPage", closesPalette: true,
        opensWhereKeysChoose: false, project: (projection, row, remember) =>
            PaletteProjection.Primary(projection.Settings(row, remember)));

    /// Shows a Space through the pager.
    public static readonly PaletteActivation ShowsSpace = new(name: "showsSpace", closesPalette: true,
        opensWhereKeysChoose: false, project: (projection, row, remember) =>
            PaletteProjection.Primary(projection.Space(row, remember)));

    /// Restores an archived tab.
    public static readonly PaletteActivation ReopensArchivedTab = new(name: "reopensArchivedTab", closesPalette: true,
        opensWhereKeysChoose: false, project: (projection, row, remember) =>
            PaletteProjection.Primary(new PaletteCommitMove(projection.Commit(new PaletteArchiveTarget(row.SubjectId!.Value), remember))));

    /// Copies a literal calculation result.
    public static readonly PaletteActivation CopiesAnswer = new(name: "copiesAnswer", closesPalette: true,
        opensWhereKeysChoose: false, project: (projection, row, remember) =>
            PaletteProjection.Primary(new PaletteCopyMove(row.Title)));

    /// Narrows to the row’s scope.
    public static readonly PaletteActivation EntersScope = new(name: "entersScope", closesPalette: false,
        opensWhereKeysChoose: false, project: (projection, row, remember) =>
            PaletteProjection.Primary(PaletteProjection.Enter(row.Scope!, "")));

    /// Every activation in wire order.
    public static IReadOnlyList<PaletteActivation> All { get; } = [SwitchesToTab, OpensAddress, Searches, RunsCommand, OpensSettingsPage,
        ShowsSpace, ReopensArchivedTab, CopiesAnswer, EntersScope];

    #endregion

    #region Variables

    /// The activation’s stable name.
    public string Name { get; }

    /// The palette closes once the row ran and remembers the pick for what
    /// was typed; otherwise it narrows to what the row names and stays open.
    public bool ClosesPalette { get; }

    /// The keys a person holds choose where the row opens: here, in a new tab
    /// behind or in front, beside it in Split View or in a Quick Window.
    public bool OpensWhereKeysChoose { get; }

    /// Builds the key choices for a row this activation runs.
    private readonly Func<PaletteProjection, PaletteRow, RememberPalettePick?,
        (PaletteKeyChoice Primary, IReadOnlyList<PaletteKeyChoice> Alternates)> project;

    #endregion

    #region Constructors

    /// Binds the legacy activation facts and its typed move projection.
    private PaletteActivation(string name, bool closesPalette, bool opensWhereKeysChoose,
        Func<PaletteProjection, PaletteRow, RememberPalettePick?,
            (PaletteKeyChoice Primary, IReadOnlyList<PaletteKeyChoice> Alternates)> project) {
        Name = name;
        ClosesPalette = closesPalette;
        OpensWhereKeysChoose = opensWhereKeysChoose;
        this.project = project;
    }

    #endregion

    #region Actions - Lookup

    /// Looks up an activation by its stable name.
    public static PaletteActivation? Named(string? name) => All.FirstOrDefault(activation => activation.Name == name);

    /// Binds this row's primary and alternate moves.
    internal (PaletteKeyChoice Primary, IReadOnlyList<PaletteKeyChoice> Alternates) Project(PaletteProjection projection,
        PaletteRow row, RememberPalettePick? remember) => project(projection, row, remember);

    #endregion
}
