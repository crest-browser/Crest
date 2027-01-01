using CrestCore.Application;

namespace CrestCore.Contracts;

/// What `Destination`'s page shows for the workspace `WorkspaceId` names, on
/// a system that offers `SystemFeatures`: its sections and rows as this device
/// offers them now, with each row's present value and what changing it
/// commits. Only a destination that describes its page may be asked for;
/// asking for another is a programming error. Refused with `UnknownWorkspace`
/// for a workspace this device does not hold. Search's rows read the
/// device's search catalog, and Links names the Space the window `WindowId`
/// shows while none is chosen, so their changes refresh the page too.
/// `CoversWindow` says the page lies over the window its choices change, which
/// places Appearance's groups so the ones that preview that window stand
/// together.
[RefreshedBy<SettingsDestination>(typeof(EnginesChanged), typeof(WorkspaceClosed))]
public sealed record SettingsPageContent(SettingsDestination Destination, Guid WorkspaceId,
    IReadOnlyList<OperatingSystemFeature> SystemFeatures, Guid? WindowId = null, bool CoversWindow = false) : Query<SettingsPageContentAnswer> {
    #region Actions - Answering

    internal override SettingsPageContentAnswer Answer(CrestApp app) {
        ArgumentNullException.ThrowIfNull(Destination);
        var context = SettingsPageContext.Create(app, WorkspaceId, SystemFeatures, windowId: WindowId, coversWindow: CoversWindow);
        return Destination.Content(context);
    }

    #endregion
}
