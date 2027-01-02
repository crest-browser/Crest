using CrestCore.Application;

namespace CrestCore.Contracts;

/// Applies a row's edit or asks the person how to resolve it.
public sealed record ApplyShortcutEdit(ShortcutEdit Edit) : ShortcutIntent {
    #region Actions - Device

    internal override void Apply(Device device, CoreTurn turn) {
        if (Edit.Apply(device, turn) is { } question) turn.Changes.Publish(new ShortcutQuestionAsked(question));
    }

    #endregion
}
