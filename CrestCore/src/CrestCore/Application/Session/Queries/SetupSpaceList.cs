using CrestCore.Application;

namespace CrestCore.Contracts;

/// The Spaces setup will leave, grouped without sending tabs or history to the form.
[RefreshedBy(typeof(SetupDraftChanged), typeof(SetupFlowChanged), typeof(WorkspaceChanged), typeof(WorkspaceClosed))]
public sealed record SetupSpaceList(Guid WorkspaceId) : Query<SetupSpaceListAnswer> {
    #region Actions - Answering

    internal override SetupSpaceListAnswer Answer(CrestApp app) {
        var draft = app.Device.ManualSetup(WorkspaceId);
        if (draft is null) return new([], []);
        var spaces = draft.Spaces;
        List<Guid> incoming = [];
        if (app.Device.ImportReview(WorkspaceId) is { HasIncludedSpaces: true } review) {
            // Use the review's group decisions without rebuilding the imported session and its tabs.
            var replaceSeed = app.Device.Workspace(WorkspaceId).Current.DisposableSeedMarker is not null;
            List<SetupDraftSpace> listed = replaceSeed ? [] : [.. spaces.Where(space => !space.IsNew)];
            var existing = spaces.Select(space => space.SpaceId).ToHashSet();
            foreach (var (item, primary) in review.IncludedSpaces()) {
                var id = item.Source.Id;
                if (!item.MakesNewSpace || !existing.Add(id)) continue;
                incoming.Add(id);
                listed.Add(new(id, item.Source.OwnProfileId, IsNew: false, item.Customization, primary));
            }
            listed.AddRange(spaces.Where(space => space.IsNew));
            spaces = listed;
        }

        var ids = spaces.Select(space => space.SpaceId).ToHashSet();
        var members = spaces.ToLookup(space => space.PrimaryId);
        return new([.. spaces.Where(space => space.PrimaryId is not { } primary || !ids.Contains(primary))
            .Select(space => new SetupSpaceGroup(space, [.. members[space.SpaceId]]))], incoming);
    }

    #endregion
}

public sealed record SetupSpaceListAnswer(IReadOnlyList<SetupSpaceGroup> Groups, IReadOnlyList<Guid> Incoming);

public sealed record SetupSpaceGroup(SetupDraftSpace Primary, IReadOnlyList<SetupDraftSpace> Members);
