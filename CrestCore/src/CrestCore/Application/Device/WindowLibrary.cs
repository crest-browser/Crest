using CrestCore.Contracts;

namespace CrestCore.Application;

/// A window keeps a draft for each view of its open Library. Only the
/// active view can change a draft. Nothing here is saved or copied when
/// the person opens a second window.
internal sealed class WindowLibrary {
    #region Variables

    private readonly Dictionary<UtilitySurface, LibraryDraft> drafts = [];

    internal LibraryDraft? Current {
        get;
        private set {
            field = value;
            Pages = null;
            Depth = 0;
            pending = null;
        }
    }

    internal UtilityList.Pages? Pages { get; set; }
    internal int Depth { get; set; }
    private (Guid Id, LibrarySelection Selection)? pending;

    #endregion

    #region Actions - Views

    /// A new identity retires every field and menu from the outgoing view,
    /// even when a person goes back to the same view before a reply arrives.
    internal LibraryDraft Present(LibraryVisit visit, SpaceState space, UtilitySurface surface) {
        Retain(space.Id, space.ProfileId);
        Current = drafts.TryGetValue(surface, out var draft)
            ? draft with { Visit = visit }
            : new(visit, space.Id, space.ProfileId, surface, "", []);
        return Current;
    }

    /// A menu takes the identity of the view in which it opens.
    internal static LibraryDraft? Shown(MenuSpace scope, UtilitySurface surface) {
        var device = scope.App.Device;
        if (scope.WindowId is not { } id || device.OpenWindow(id) is not { } window || window.WorkspaceId != scope.WorkspaceId)
            return null;
        lock (device.Gate) {
            var view = window.Library.Current;
            return view is not null && view.Surface == surface && view.SpaceId == scope.Space.Id && view.ProfileId == scope.Space.ProfileId
                ? view : null;
        }
    }

    internal void Retain(Guid spaceId, Guid? profileId) {
        if (Current is { } view && (view.SpaceId != spaceId || view.ProfileId != profileId)) Close();
    }

    internal void Close() {
        Current = null;
        drafts.Clear();
    }

    #endregion

    #region Actions - Clearing

    internal void Remember(Guid id, LibrarySelection selection) => pending = (id, selection);

    internal LibrarySelection? TakeReview(Guid id) {
        if (pending is not { } review || review.Id != id) return null;
        pending = null;
        return review.Selection;
    }

    #endregion

    #region Actions - Editing

    internal void Update(LibraryDraft draft) {
        if (Current is { } current && draft.SearchText == current.SearchText && draft.Chips.SequenceEqual(current.Chips)) return;
        Current = draft with { Visit = draft.Visit with { Revision = draft.Visit.Revision + 1 } };
        drafts[draft.Surface] = Current;
    }

    #endregion
}
