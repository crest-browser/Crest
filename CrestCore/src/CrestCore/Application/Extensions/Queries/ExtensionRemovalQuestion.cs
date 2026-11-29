using CrestCore.Application;

namespace CrestCore.Contracts;

/// The question whether to remove the extension `ExtensionId` the engine of
/// `Engine` installed in Space `SpaceId`, as the Mac's
/// `BrowserExtensionSettingsPane` asks it: headed Remove Extension?, saying,
/// where other Spaces of a group share the Space's profile, that it leaves
/// every one of them; then Remove from the Space, drawn as destructive and
/// pressed by neither Return nor Escape, which commits `ChangeExtension` with
/// `ExtensionChange.Remove`, and Cancel, which answers Escape and only closes
/// the question. Refused as `ChangeExtension` refuses the change: as
/// `Extensions.Reachable` refuses the Space, with `UnknownExtension` for an
/// extension the engine did not list there, or has not listed yet, and with
/// `ExtensionNotChangeable` for one the person may not change.
public sealed record ExtensionRemovalQuestion(Guid SpaceId, EngineKind Engine, string ExtensionId) : Query<PromptSurface> {
    #region Actions - Answering

    internal override PromptSurface Answer(CrestApp app) {
        var (space, engine) = app.Extensions.Reachable(SpaceId, Engine);
        var extension = app.Extensions.Listed(engine, space.ProfileId)?.FirstOrDefault(listed => listed.Id == ExtensionId)
            ?? throw new Rejected(new UnknownExtension(ExtensionId));
        if (!extension.Changeable) throw new Rejected(new ExtensionNotChangeable(ExtensionId));
        var group = app.Device.Persistent() is (_, var workspace)
            && workspace.Current.Spaces.Any(other => other.Id != space.Id && other.ProfileId == space.ProfileId);
        return new ButtonPrompt(new(PromptLabel.RemoveExtensionQuestion.Plain(),
            group ? [PromptLabel.RemovedFromGroup.Naming(new PromptLiteralText(extension.Name))] : [], [
                new(PromptLabel.RemoveFromSpace.Naming(new PromptLiteralText(space.Settings.Name)), AccessibilityTitle: null,
                    IsDestructive: true, IsDefault: false, AnswersEscape: false,
                    new PromptCommitMove(new ChangeExtension(space.Id, Engine, ExtensionId, ExtensionChange.Remove))),
                new(PromptLabel.Cancel.Plain(), AccessibilityTitle: null, IsDestructive: false, IsDefault: false, AnswersEscape: true,
                    new PromptDismissMove())
            ], Warns: false));
    }

    #endregion
}
