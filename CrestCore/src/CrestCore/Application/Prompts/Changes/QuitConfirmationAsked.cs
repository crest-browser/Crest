namespace CrestCore.Contracts;

/// The person chose to confirm before quitting. Only the requester shows
/// this question, with the option to stop asking.
public sealed record QuitConfirmationAsked(Guid PromptId, Guid RequestId) : Change {
    #region Actions - Prompts

    internal override Guid? AskedPromptId => PromptId;

    #endregion
}
