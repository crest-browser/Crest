using CrestCore.Application;

namespace CrestCore.Contracts;

/// The capture a window may ask to share another tab in `SpaceId` of the
/// workspace `WorkspaceId`, with the pages it may share instead. None for a
/// Space that runs no capture it may switch, one whose profile a locked Space
/// holds, and one where more than one capture could switch.
public sealed record CanSwitchSharedTab(Guid WorkspaceId, Guid SpaceId) : Query<SharedTabSwitchOptions> {
    #region Actions - Answering

    internal override SharedTabSwitchOptions Answer(CrestApp app) =>
        app.Pages.SwitchableTabShare(WorkspaceId, SpaceId);

    #endregion
}
