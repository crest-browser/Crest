using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// <summary>Ranks the palette for one edit and gives the field and each row their moves.</summary>
/// <param name="Origin">The window, Space and source this palette speaks for.</param>
/// <param name="Text">The exact field text.</param>
/// <param name="Narrowing">The filter the field has entered.</param>
/// <param name="AllowsCompletion">Whether this edit can show a continuation.</param>
/// <param name="Pasteboard">The opening pasteboard text, when the host can offer it.</param>
/// <param name="Remote">Suggestions from the request address the previous answer supplied.</param>
[RefreshedBy(typeof(WindowChanged), typeof(WindowClosed), typeof(WorkspaceChanged), typeof(WorkspaceClosed),
    typeof(SpacesChanged), typeof(TabsChanged), typeof(FoldersChanged), typeof(HistoryChanged), typeof(ArchiveChanged),
    typeof(SpaceLockChanged), typeof(SpaceSettingsChanged), typeof(AppPreferencesChanged),
    typeof(SearchCatalogChanged), typeof(EnginesChanged), typeof(PageOpened), typeof(PageChanged), typeof(PageRemoved),
    typeof(TransientPagePromoted))]
public sealed record PaletteMatches(PaletteOrigin Origin, string Text, PaletteNarrowing Narrowing, bool AllowsCompletion,
    string? Pasteboard, PaletteRemoteReply? Remote) : Query<PaletteFrame> {
    #region Variables

    /// Only capture holds the app lock.
    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    /// Captures the window's inputs, then ranks and projects them outside the lock.
    internal override PaletteFrame Answer(CrestApp app) {
        var device = app.Device;
        DevicePlatform platform = device.Platform;
        Palette palette;
        PaletteSuggestions inputs;
        lock (app.Gate) {
            var (window, workspace, space) = device.PaletteSource(Origin, app.Pages, followsWindow: true, allowsLocked: true);
            palette = device.CapturePalette(workspace, space.Id, Origin.TabId, app.Pages.OpensInternalPages, app.Clock.Now,
                searchesCommandTerms: true);
            var surface = Origin.Surface;
            var catalog = device.PaletteCatalog(app);
            var commands = surface.OffersCommands && (surface.OffersRestingCommands || !string.IsNullOrWhiteSpace(Text))
                ? device.PaletteCommands(window, workspace, catalog) : [];
            var settings = surface.OffersSettings ? catalog.Pages : [];
            inputs = Narrowing.Apply(new PaletteSuggestions(Origin.WindowId, Text, commands, settings, [], Provider: null, Scope: null,
                AllowsCompletion, platform.SupportsPasteAndGo ? Pasteboard : null, Origin.SpaceId), device.SearchCatalog);
        }
        return palette.Frame(Origin, platform, inputs, Remote);
    }

    #endregion
}
