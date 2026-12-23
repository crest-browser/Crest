namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    // Closes every open folder of the shown Space, however deep. It came after
    // people could customize, so it waits for the keys a person chooses.
    public static readonly BrowserCommand CollapseAllFolders = new(Kinds.CollapseAllFolders, name: "collapseAllFolders",
        CommandSection.Folders, title: "Collapse All Folders", symbol: "rectangle.compress.vertical",
        searchTerms: "close fold folders sidebar tidy", availableWhen: (facts, _) => facts.HasOpenFolder,
        tags: [CommandTag.Organizing],
        perform: run => {
            if (run.ShownSpace is { } space) run.TryCommit(new CollapseAllFolders(run.WorkspaceId, space.Id));
        });

    #endregion
}
