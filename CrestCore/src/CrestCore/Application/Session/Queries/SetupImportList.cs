using CrestCore.Application;

namespace CrestCore.Contracts;

/// Only what the import review draws. Tabs, credentials, profiles and file paths stay out of the form.
[RefreshedBy(typeof(SetupFlowChanged), typeof(WorkspaceChanged), typeof(WorkspaceClosed))]
public sealed record SetupImportList(Guid WorkspaceId) : Query<SetupImportListAnswer> {
    #region Actions - Answering

    internal override SetupImportListAnswer Answer(CrestApp app) {
        if (app.Device.ImportReview(WorkspaceId) is not { } review) throw new Rejected(new NoSetup());
        var session = app.Device.Workspace(WorkspaceId).Current;
        Dictionary<Guid, string> names = [];
        List<SetupImportRow> rows = [];
        foreach (var (space, primary) in review.IncludedSpaces()) {
            var id = space.Source.Id;
            var name = space.ShownName;
            names[id] = name;
            var detail = space.DestinationId is not null ? SetupLabel.ImportJoinsSpace
                : primary is not null ? SetupLabel.ImportSubSpace : SetupLabel.ImportNewSpace;
            var related = space.DestinationId ?? primary;
            var look = space.Customization;
            rows.Add(new(id, space.DestinationId, name, look.Symbol, look.Branding, look.Branding.Paint(),
                space.IncludedTabIds.Count, detail, related is { } other
                    ? names.GetValueOrDefault(other) ?? session.Space(other)?.Settings.Name : null));
        }
        var spaces = review.Spaces;
        return new(rows, spaces.Sum(space => space.PasswordCount), spaces.Any(space => space.BringsPasswords && space.PasswordCount > 0),
            spaces.Where(space => space.BringsPasswords).Sum(space => space.InsecurePasswordCount),
            spaces.SelectMany(space => space.Extensions).DistinctBy(extension => extension.ExtensionId).Count(),
            spaces.Any(space => space.IncludedExtensionIds.Count != 0));
    }

    #endregion
}

public sealed record SetupImportListAnswer(IReadOnlyList<SetupImportRow> Rows, int PasswordCount, bool IncludesPasswords,
    int InsecurePasswordCount, int ExtensionCount, bool IncludesExtensions);

public sealed record SetupImportRow(Guid Id, Guid? DestinationId, string Name, string Symbol, SpaceBranding Branding,
    SpacePaint Paint, int TabCount, SetupLabel Detail, string? RelatedSpace);
