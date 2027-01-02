using CrestCore.Application;

namespace CrestCore.Contracts;

/// Clears only the Space and profile the person confirmed. A change in ownership
/// or sharing invalidates the confirmation before history or engine data is touched.
/// The engines report completion with `DataDeleted` under `RequestId`.
public sealed record ClearSpaceBrowsingData(Guid WorkspaceId, Guid SpaceId, Guid ProfileId, bool SharesProfile, Guid RequestId,
    BrowsingDataRange Range, IReadOnlyList<BrowsingDataCategory> Categories) : TurnIntent {
    #region Actions - Confirmation

    internal static ClearSpaceBrowsingData For(SettingsPageContext context, Guid requestId, BrowsingDataRange range,
        IReadOnlyList<BrowsingDataCategory> categories) =>
        new(context.WorkspaceId, context.Space.Id, context.Space.ProfileId, context.SharingPrimary is not null, requestId, range, categories);

    #endregion

    #region Actions - Routing

    internal override void Run(CoreTurn turn) {
        var app = turn.App;
        var context = SettingsPageContext.Create(app, WorkspaceId, [], SpaceId);
        if (context.Workspace.IsDeleting(SpaceId)) throw new Rejected(new SpaceBeingDeleted(SpaceId));
        if (context.Space.ProfileId != ProfileId || SharesProfile != (context.SharingPrimary is not null))
            throw new Rejected(new SpaceProfileChanged(SpaceId));

        var deletion = new DeleteBrowsingData(RequestId, ProfileId, context.WorkspaceKind.IsPrivate, Range, Categories);
        deletion.Guard(app.Device);
        if (Categories.Any(category => category.ClearsHistory)) new ClearHistory(WorkspaceId, SpaceId, Range).Commit(app, turn.Changes);
        app.DataDeletions.Handle(deletion, turn);
    }

    #endregion
}
