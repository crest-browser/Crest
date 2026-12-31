using CrestCore.Application;

namespace CrestCore.Contracts;

/// Delete in a recorder clears the whole row or just the number being edited.
public sealed record ClearRecordedShortcut(ShortcutSubject Subject) : ShortcutIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) {
        if (Subject.Offered(turn.Offered)) Subject.Clearing.Apply(device, turn);
    }

    #endregion
}
