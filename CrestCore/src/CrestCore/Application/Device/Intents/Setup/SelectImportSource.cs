using CrestCore.Application;

namespace CrestCore.Contracts;

/// Replaces the browser to import from, clearing its previous review. A host
/// that offers a profile picker waits to read until a profile is chosen.
public sealed record SelectImportSource(ImportSource? Source, bool Read = true) : SetupFlowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) => device.ReviseFlow(turn.Changes, (current, _) => {
        var flow = Device.Idle(current);
        bool unavailable = Source is not null && !flow.Offered.Contains(Source);
        return flow with {
            Source = unavailable ? null : Source,
            Phase = Read && Source is not null && !unavailable ? SetupPhase.Reading : SetupPhase.Idle,
            Review = null,
            Failure = unavailable ? new(SetupFailureReason.SourceUnavailable, Source, null) : null
        };
    });

    #endregion
}
