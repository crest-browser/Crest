using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class Device {
    #region Actions - Palette catalog

    /// Captures the commands the current engines and window offer to the palette.
    internal IReadOnlyList<PaletteCommand> PaletteCommands(Window window, NativeSessionAuthority workspace, EngineRoster engines,
        bool includesRestingCommands, bool isResting) {
        if (isResting && !includesRestingCommands) return [];
        WindowCommandFacts facts;
        lock (gate) facts = window.CommandFacts(workspace.Current, workspace.IsPrivateBrowsing);
        return [.. Engines.OfferedCommands(engines, Platform)
            .Where(command => command.OffersInPalette && (!command.WaitsInPaletteUntilAvailable || command.IsAvailable(facts)))
            .Select(command => new PaletteCommand(command, command.Title, command.Section.Title))];
    }

    /// Captures the Settings pages searched by the palette from the same catalog as the Settings window.
    internal IReadOnlyList<PaletteSettingsPage> PaletteSettingsPages(CrestApp app) =>
        [.. new SettingsCatalog().Answer(app).Offered.Select(destination =>
            new PaletteSettingsPage(destination.Name, destination.Title, $"{destination.Subtitle} {destination.SearchTerms}"))];

    #endregion
}
