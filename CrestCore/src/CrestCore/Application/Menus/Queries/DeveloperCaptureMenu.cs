using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The Capture Window control in BrowserDeveloperToolbar.
public sealed record DeveloperCaptureControl(string Title, string Symbol);

#endregion

/// The full-page actions in BrowserDeveloperCaptureOptions.
public sealed record DeveloperCaptureMenu(CommandContext Context, bool OffersImageClipboard) : Query<MenuAnswer> {
    #region Static Variables

    private static readonly DeveloperCaptureControl Window = new("Capture Window", "rectangle.inset.filled");

    #endregion

    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        var run = CommandExecution.Create(app, Context, new ChangeFeed());
        return new(Rows(run, OffersImageClipboard));
    }

    internal static DeveloperCaptureControl? Control(DevicePlatform platform) =>
        platform.SupportsDeveloperToolbar && platform.Pages.SupportsFullPageCapture ? Window : null;

    internal static MenuSubmenuRow? Submenu(CommandExecution run, bool offersImageClipboard) {
        if (Control(run.App.Device.Platform) is not { } control) return null;
        var rows = Rows(run, offersImageClipboard);
        return new(new MenuLiteralTitle(control.Title), new SymbolMenuIcon(control.Symbol), rows,
            IsEnabled: rows.Any(row => row.IsEnabled));
    }

    private static IReadOnlyList<MenuActionRow> Rows(CommandExecution run, bool offersImageClipboard) {
        if (Control(run.App.Device.Platform) is null) return [];
        bool canCapture = PageFor(run) is not null;
        return [.. DeveloperCaptureAction.All
            .Where(action => action.IsOffered(offersImageClipboard))
            .Select(action => action.Row(canCapture))];
    }

    internal static CommandPage? PageFor(CommandExecution run) =>
        Control(run.App.Device.Platform) is not null && !run.IsShownSpaceLocked
            && run.CommandPage is { HasDocument: true, Live: { Url: not null, Failure: null } } page
            && page.Supports(EngineCapability.FullPageCapture) ? page : null;

    #endregion
}
