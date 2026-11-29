using CrestCore.Application;

namespace CrestCore.Contracts;

/// The menu of a saved site permission's row in the Space `SpaceId`'s
/// privacy settings, as the Mac's `BrowserSitePermissionRecordRow` lays it
/// out: allowed, where neither the system nor the app's settings decide;
/// blocked; then forgetting the choice. A choice the Space no longer keeps
/// answers no rows.
public sealed record SitePermissionRecordMenu(Guid SpaceId, Guid RecordId) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        var groups = app.Device.PermissionGroups();
        SitePermissionRecordState? record;
        lock (app.Device.Gate) record = app.Device.PermissionRecords(SpaceId, groups).FirstOrDefault(kept => kept.Id == RecordId);
        if (record is null) return new([]);
        var subject = new SitePermissionMenuSubject(record.SpaceId, record.Origin, record.Permission, record.Detail);
        var menu = new MenuBuilder();
        if (!record.Permission.FollowsAppSettings) menu.Add(SitePermissionMenuAction.Allow.Row(subject));
        return menu.Add(SitePermissionMenuAction.Block.Row(subject))
            .Separator()
            .Add(ForgetSitePermissionChoice.Row(record))
            .Build();
    }

    #endregion
}
