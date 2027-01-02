using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// Applies the review's password choice only to Spaces offering saved passwords.
public sealed record IncludeAllImportPasswords(bool Included) : SetupFlowIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) => device.ReviseFlow(turn.Changes, (flow, _) =>
        Device.Editing(flow, review => review with {
            Spaces = [.. review.Spaces.Select(space => space.PasswordCount > 0 ? space with { IncludesPasswords = Included } : space)]
        }));

    #endregion
}
