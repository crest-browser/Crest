using CrestCore.Application;

namespace CrestCore.Contracts;

/// Whether the save flow can export this workspace, independently of any current unlock grants.
[RefreshedBy(typeof(SpaceSettingsChanged), typeof(SpacesChanged), typeof(WorkspaceClosed), typeof(WorkspaceOpened))]
public sealed record WorkspaceAllowsProtectedExport(Guid WorkspaceId) : Query<bool> {
    #region Actions - Answering

    internal override bool Answer(CrestApp app) =>
        ExportWorkspace.AllowsProtectedExport(app.Device.Platform, app.Device.Workspace(WorkspaceId).AcceptedSession);

    #endregion
}
