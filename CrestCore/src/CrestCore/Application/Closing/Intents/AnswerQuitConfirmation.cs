using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person's response to Quit Crest and the state of Don't Ask Again.
/// Cancel never changes the preference, even with the box checked.
public sealed record AnswerQuitConfirmation(Guid PromptId, bool Quits, bool StopsAsking) : PromptIntent(PromptId) {
    #region Actions - Closing

    internal override void Apply(CoreTurn turn) => turn.Closing.Answer(this, turn);

    #endregion
}
