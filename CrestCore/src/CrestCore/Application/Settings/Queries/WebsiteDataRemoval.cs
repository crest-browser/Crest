using CrestCore.Application;

namespace CrestCore.Contracts;

/// What Remove All on a Space's website data commits, asked when the person
/// presses it, as the Mac's `BrowserWebsiteDataSection` asks before removing
/// every site's data: the question naming the Space, its message saying
/// whether the group's other Spaces are signed out too, and, once confirmed,
/// the deletion `RequestId` names of every site's cookies, storage and cache
/// in the Space's profile, of all time, in memory alone for a private
/// window's. The platform names the request, so it can say how it went.
/// Refused with `UnknownWorkspace` or `UnknownSpace`.
[RefreshedBy(typeof(SpaceSettingsChanged), typeof(SpacesChanged), typeof(WorkspaceChanged), typeof(WorkspaceClosed))]
public sealed record WebsiteDataRemoval(Guid WorkspaceId, Guid SpaceId, Guid RequestId) : Query<SettingsConfirmedCommit> {
    #region Actions - Answering

    internal override SettingsConfirmedCommit Answer(CrestApp app) {
        var context = SettingsPageContext.Create(app, WorkspaceId, [], SpaceId);
        var clearing = ClearSpaceBrowsingData.For(context, RequestId, BrowsingDataRange.AllTime,
            [.. BrowsingDataCategory.All.Where(category => category.ClearsBySite)]);
        return new SettingsConfirmedCommit(
            new SettingsLabelNamedText(SettingsLabel.RemoveAllWebsiteDataQuestion, new SettingsLiteralText(context.Space.Settings.Name)),
            new SettingsLabelText(clearing.SharesProfile ? SettingsLabel.SignedOutOfGroup : SettingsLabel.SignedOutOfSpace),
            new SettingsLabelText(SettingsLabel.RemoveAll), IsDestructive: true, clearing);
    }

    #endregion
}
