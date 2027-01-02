using CrestCore.Application;

namespace CrestCore.Contracts;

/// What a key, a button, a menu's row or an agent asks a command turn to do.
public sealed record CommandCall(BrowserCommand Command);

/// What one call would do now, which everything that shows a command draws.
/// `IsOn` says whether what the command turns on or off is on, or null for
/// one that turns nothing. `Obstacle` is why it would do nothing, or null
/// while it can run, and `Availability` distinguishes a temporary obstacle
/// from a capability the engine lacks. `TellsObstacle`
/// says that asking for it anyway tells the person why, so its keys still
/// answer. `Title` and `Icon` are there only while the command's own are not
/// right, and `Runs` names the command it runs now where it stands for
/// several, whose keys are the ones that do the same.
public sealed record CommandReading(CommandCall Call, bool? IsOn, Rejection? Obstacle, CommandAvailability Availability,
    bool TellsObstacle = false, MenuTitle? Title = null, MenuIcon? Icon = null, BrowserCommand? Runs = null);

/// Every command this device offers as it stands in the place `Context` names,
/// answered together, so one question serves everything a window draws. A
/// platform asks when what it says of the window or page changes and when a
/// change named here arrives, and draws the last answer until then. With
/// `Only`, it answers for that command alone, as a key asks.
[RefreshedBy(typeof(WindowChanged), typeof(WindowClosed), typeof(WorkspaceChanged), typeof(WorkspaceClosed), typeof(SpacesChanged),
    typeof(TabsChanged), typeof(FoldersChanged), typeof(ArchiveChanged), typeof(SpaceSettingsChanged), typeof(SpaceLockChanged),
    typeof(EnginesChanged), typeof(FilterListsChanged), typeof(SiteContentBlockingChanged), typeof(PagePreferencesChanged),
    typeof(SiteZoomChanged), typeof(DeviceLayoutChanged), typeof(AppPreferencesChanged), typeof(PageOpened), typeof(PageChanged), typeof(PageRemoved), typeof(TransientPagePromoted))]
public sealed record CommandReadings(CommandContext Context, BrowserCommand? Only = null) : Query<IReadOnlyList<CommandReading>> {
    #region Actions - Answering

    /// Reads each offered command against the place as it stands.
    internal override IReadOnlyList<CommandReading> Answer(CrestApp app) {
        Func<EngineCapability, bool> supports = app.RegisteredEngines().Offered.Contains;
        if (Only is not null) {
            if (!Only.IsOffered(app.Device, supports)) return [];
            return [new CommandPlace(app, Context).Reading(Only.Call)];
        }
        var place = new CommandPlace(app, Context);
        var readings = new List<CommandReading>(BrowserCommand.All.Count);
        foreach (var command in BrowserCommand.All)
            if (command.IsOffered(app.Device, supports)) readings.Add(place.Reading(command.Call));
        return readings;
    }

    #endregion
}
