using CrestCore.Application;

namespace CrestCore.Contracts;

/// Changes a Space's save prompt without sending its folder access token through a rendered form.
public sealed record SetSpaceAsksWhereToSave(Guid SpaceId, bool AsksWhereToSave) : DevicePreferenceIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) =>
        device.ChangeDownloads(SpaceId, turn.Changes, kept => kept with { AsksWhereToSave = AsksWhereToSave });

    #endregion
}
