using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// What a row asks after an edit. The answer either commits the replacement
/// the person saw or returns to the same recorder for different keys.
public sealed record ShortcutQuestion(ShortcutRecording Recording, IReadOnlyList<KeyCap> Caps, SettingsText Message,
    SettingsText AnswerTitle, ShortcutEdit? Replacement);

/// Only the Settings row that sent the edit asks this question.
public sealed record ShortcutQuestionAsked(ShortcutQuestion Question) : Change;

#endregion

/// A request for recorded or default keys. Missing recorded keys are invalid.
/// Only the core's reply to a conflict carries the revision it would replace.
public sealed record ShortcutEdit(ShortcutSubject Subject, KeyCombination? Keys, bool RestoresDefault, int? ConfirmedRevision = null) {
    #region Actions - Editing

    /// Validates and commits under the same lock. An old confirmation may
    /// never take a chord from a command that acquired it after the question.
    internal ShortcutQuestion? Apply(Device device, CoreTurn turn) {
        lock (device.Gate) {
            if (!Subject.Offered(turn.Offered) || ConfirmedRevision is { } revision && revision != device.ShortcutRevision)
                return null;
            var confirmed = ConfirmedRevision is not null;
            try {
                if (RestoresDefault) Subject.Restoring(confirmed).Apply(device, turn);
                else if (Keys is not null && Subject.Accepts(Keys, turn.Offered)) Subject.Assigning(Keys, confirmed).Apply(device, turn);
                else return Invalid(device.Platform);
                return null;
            } catch (Rejected refusal) when (refusal.Rejection is ShortcutIssue issue) {
                var caps = RestoresDefault ? Subject.DefaultCaps(device.Shortcuts(turn.Offered)) : KeyCap.Of(Keys!, device.Platform);
                return issue.Ask(this, device, caps);
            }
        }
    }

    internal ShortcutQuestion Invalid(DevicePlatform platform) => Retry([], new SettingsLabelText(Subject.UsableKeys(platform)));

    internal ShortcutQuestion Retry(IReadOnlyList<KeyCap> caps, SettingsText message) =>
        new(Subject.Recording, caps, message, new SettingsLabelText(SettingsLabel.TryOtherKeys), Replacement: null);

    #endregion
}
