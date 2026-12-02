using CrestCore.Application;

namespace CrestCore.Contracts;

/// The window commands offered on the Windows taskbar, in Dock menu order.
/// The system lists open windows itself. No workspace, page or history data
/// goes into the jump list.
public sealed record TaskbarCommands() : Query<IReadOnlyList<DockMenuCommand>> {
    #region Actions - Answering

    internal override IReadOnlyList<DockMenuCommand> Answer(CrestApp app) {
        var platform = app.Device.Platform;
        return platform.SupportsTaskbarIntegration
            ? [.. DockMenuCommand.All.Where(choice => choice.Command.SupportsPlatform(platform))]
            : [];
    }

    #endregion
}
