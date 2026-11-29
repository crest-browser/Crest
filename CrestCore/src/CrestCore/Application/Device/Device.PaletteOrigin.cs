using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

#region Types

/// <summary>The current state required to commit a palette pick.</summary>
/// <param name="App">The app receiving the pick.</param>
/// <param name="Changes">The turn's change feed.</param>
/// <param name="Workspace">The workspace owning the origin.</param>
/// <param name="Space">The validated origin Space.</param>
internal sealed record PaletteCommitContext(CrestApp App, ChangeFeed Changes, NativeSessionAuthority Workspace, SpaceState Space);

#endregion

internal sealed partial class Device {
    #region Actions - Palette source

    /// Resolves a source with the window that owns it and checks the named tab and page.
    internal (Window Window, NativeSessionAuthority Workspace, SpaceState Space) PaletteSource(PaletteOrigin origin, Pages pages,
        bool followsWindow, bool allowsLocked) {
        var window = Opened(origin.WindowId);
        var workspace = Workspace(window.WorkspaceId);
        var state = workspace.Current;
        var space = Available(state, origin.SpaceId) ?? throw new Rejected(new UnknownSpace(origin.SpaceId));
        if (!allowsLocked && workspace.IsLocked(space)) throw new Rejected(new SpaceLocked(space.Id));
        if (followsWindow && origin.Surface.FollowsWindow && (window.ShownSpaceId != space.Id
            || (origin.TabId is { } shown ? !window.OnScreen(state).Contains(shown) : window.Tab(space.Id) is not null)))
            throw new Rejected(new PaletteSourceChanged(origin.WindowId));
        if (origin.TabId is { } tab && !space.Tabs.Any(candidate => candidate.Id == tab))
            throw new Rejected(new UnknownTab(tab));
        if (origin.Surface.RequiresStartPage && !space.Tabs.Any(candidate => candidate.Id == origin.TabId && candidate.IsStartPage))
            throw new Rejected(new PaletteSourceChanged(origin.WindowId));
        if (origin.Surface.OpensNatively) {
            if (origin.TabId is not null || origin.PageId is null) throw new Rejected(new PaletteSourceChanged(origin.WindowId));
            workspace.RequirePendingTransient(origin.PageId);
        }
        if (origin.PageId is { } pageId && (pages.Hosted(pageId) is not { Phase.HoldsEnginePage: true } page
            || page.WorkspaceId != workspace.WorkspaceId
            || page.SpaceId != space.Id || page.TabId != origin.TabId || page.WindowId != origin.WindowId))
            throw new Rejected(new PaletteSourceChanged(origin.WindowId));
        return (window, workspace, space);
    }

    /// Captures an immutable palette question's Space, tab exclusion, preferences and memory.
    internal Palette CapturePalette(NativeSessionAuthority workspace, Guid spaceId, Guid? excludedTab, bool allowsInternalPages,
        DateTimeOffset now, bool searchesCommandTerms = false) {
        var session = workspace.Current;
        var space = Available(session, spaceId);
        if (space is not null && workspace.IsLocked(space)) space = null;
        var others = session.Spaces.Where(other => other.Id != spaceId && Available(session, other.Id) is not null).ToList();
        var preferences = PersistentPreferences() ?? session.AppPreferences ?? AppPreferences.Default;
        var memory = MemoryOf(space is null ? spaceId : session.RecordsOwner(space).Id);
        return new(space is null ? null : session.Searched(space), excludedTab, workspace.Kind.IsPrivate, allowsInternalPages,
            preferences, SearchCatalog, memory, others, now) { SearchesCommandTerms = searchesCommandTerms };
    }

    #endregion
}
