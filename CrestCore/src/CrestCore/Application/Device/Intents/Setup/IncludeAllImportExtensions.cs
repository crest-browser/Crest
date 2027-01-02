using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// One review change for the whole browser, regardless of how many extensions it offers.
public sealed record IncludeAllImportExtensions(bool Included) : SetupFlowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) => device.ReviseFlow(turn.Changes, (flow, _) =>
        Device.Editing(flow, review => review with {
            Spaces = [.. review.Spaces.Select(space => space with {
                IncludedExtensionIds = Included ? [.. space.Extensions.Select(extension => extension.ExtensionId)] : []
            })]
        }));

    #endregion
}
