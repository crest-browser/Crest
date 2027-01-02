using CrestCore.Application;

namespace CrestCore.Contracts;

/// The review is imported, with `PasswordCount` of its passwords, and
/// `UnsavedPasswordCount` more that could not be saved, which the summary
/// adds to those the setup's earlier imports could not save.
public sealed record FinishImportCommit(int PasswordCount, int UnsavedPasswordCount) : SetupFlowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) => device.ReviseFlow(turn.Changes, (flow, _) => {
        if (flow.Phase != SetupPhase.Committing || flow.Review is not { } review) return flow;
        var summary = new SetupSummary(IsImport: true, review.IncludedTabCount, Math.Max(PasswordCount, 0),
            review.IncludedSpaceCount,
            Math.Max(UnsavedPasswordCount, 0) + (flow.Summary?.UnsavedPasswordCount ?? 0));
        return flow with {
            Phase = SetupPhase.Idle,
            Source = null,
            Review = null,
            Failure = null,
            Summary = summary
        };
    });

    #endregion
}
