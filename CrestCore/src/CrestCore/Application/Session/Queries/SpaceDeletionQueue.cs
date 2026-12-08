using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// A recorded deletion and whether its predecessors have finished handing over.
public sealed record QueuedSpaceDeletion(SpaceDeletionState Deletion, bool Ready);

#endregion

/// The pending erasures in this workspace, with the ones a host may start now.
public sealed record SpaceDeletionQueue(Guid WorkspaceId) : Query<IReadOnlyList<QueuedSpaceDeletion>> {
    #region Actions - Answering

    internal override IReadOnlyList<QueuedSpaceDeletion> Answer(CrestApp app) {
        var session = app.Device.Workspace(WorkspaceId).Current;
        var blocked = session.PendingHandoverDestinations();
        return [.. session.SpaceDeletions.Select(deletion => new QueuedSpaceDeletion(deletion, !blocked.Contains(deletion.SpaceId)))];
    }

    #endregion
}
