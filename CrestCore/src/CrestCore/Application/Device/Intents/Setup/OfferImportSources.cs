using CrestCore.Application;

namespace CrestCore.Contracts;

/// The browsers the platform found installed, in the order it lists them.
public sealed record OfferImportSources(IReadOnlyList<ImportSource> Installed) : SetupFlowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) => device.ReviseFlow(turn.Changes, (flow, _) =>
        flow.Source is { } source && !Installed.Contains(source)
            ? Device.Idle(flow) with { Offered = Installed, Source = null, Phase = SetupPhase.Idle, Review = null, Failure = null }
            : flow with { Offered = Installed });

    #endregion
}
