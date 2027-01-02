namespace CrestCore.Contracts;

#region Changes

/// The media sessions of the tabs a person may see now, in the order they were
/// first shown, and the page whose session owns the system's Now Playing.
/// Sessions of a locked Space, of a private window and of a page no tab owns
/// are never among them, and a Space that locks takes its sessions away in the
/// batch that says so.
public sealed record MediaSessionsChanged(IReadOnlyList<MediaSessionState> Sessions, Guid? NowPlayingPageId) : Change {
    #region Actions - Equality

    public bool Equals(MediaSessionsChanged? other) =>
        other is not null && NowPlayingPageId == other.NowPlayingPageId && Sessions.SequenceEqual(other.Sessions);

    public override int GetHashCode() => HashCode.Combine(Sessions.Count, NowPlayingPageId);

    #endregion
}

#endregion

#region Models

/// What the document `Document` plays in the page `PageId` names. `Actions`
/// are the transport controls it offers. `IsHidden` while the person hid its
/// card, which its tab's mark, `Status`, does not follow.
public sealed record MediaSessionState(Guid PageId, string Document, string? Title, string? Artist, string? Album,
    MediaPlaybackState Playback, bool Audible, bool Muted, IReadOnlyList<MediaSessionAction> Actions, bool IsHidden,
    TabStatusKind? Status) {
    #region Actions - Equality

    public bool Equals(MediaSessionState? other) => other is not null
        && (PageId, Document, Title, Artist, Album) == (other.PageId, other.Document, other.Title, other.Artist, other.Album)
        && (Playback, Audible, Muted, IsHidden, Status) == (other.Playback, other.Audible, other.Muted, other.IsHidden, other.Status)
        && Actions.SequenceEqual(other.Actions);

    public override int GetHashCode() => HashCode.Combine(PageId, Document, Title, Playback, Audible, Muted, IsHidden, Actions.Count);

    #endregion
}

/// What a page's media session reports: nothing observed yet, paused or playing.
public enum MediaPlaybackState { None, Paused, Playing }

#endregion
