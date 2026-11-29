using CrestCore.Contracts;

namespace CrestCore.Application;

/// What describing a waiting question reads: the prompt, who it belongs to,
/// the name of its Space, the address of the page that asked it as the page
/// showed it then, and the platform it is shown on.
internal sealed record PromptContext(Guid PromptId, PromptOwner Owner, string SpaceName, string? Address, DevicePlatform Platform) {
    #region Variables

    /// The name of the question's Space, as the person wrote it.
    public PromptText Space => new PromptLiteralText(SpaceName);

    #endregion

    #region Actions - Moves

    /// Sends `answer` from the question's window, which the core refuses from
    /// any other.
    public PromptMove Answering(PromptIntent answer) => new PromptCommitMove(new AnswerWindowPrompt(Owner.WindowId, answer));

    #endregion
}
