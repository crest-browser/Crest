using CrestCore.Contracts;

namespace CrestCore.Application;

/// One Quick Window or Peek: what it shows, and when a person last used it.
/// The app's lock serializes every call.
internal sealed class TransientWindow(TransientWindowState state, Guid profileId, DateTimeOffset now) {
    #region Variables

    public TransientWindowState State { get; private set; } = state;

    public Guid Id => State.Id;

    /// The profile whose website data its page uses, which its Space had as
    /// it opened there.
    public Guid ProfileId { get; private set; } = profileId;

    /// Whether it is the window in use, which never counts as unused.
    public bool IsHeld { get; private set; }

    private DateTimeOffset usedAt = now;

    /// What looks at it again once it may have gone unused.
    private IDisposable? timer;

    #endregion

    #region Actions - Activity

    /// The person used it at `now`, and holds it open while `held`.
    public void Use(DateTimeOffset now, bool held) {
        usedAt = now;
        IsHeld = held;
    }

    /// How long it may still go unused at `now`, where it may for `lifetime`.
    public TimeSpan Remaining(TimeSpan lifetime, DateTimeOffset now) => usedAt + lifetime - now;

    /// Waits on `next` in place of what it waited on before.
    public void WaitOn(IDisposable? next) {
        timer?.Dispose();
        timer = next;
    }

    #endregion

    #region Actions - Contents

    /// It shows the page `pageId` names.
    public void Show(Guid pageId) => State = State with { PageId = pageId };

    /// It browses the Space `spaceId` names with `profileId`, where it opens a
    /// page of its own at `address`.
    public void Move(Guid spaceId, Guid profileId, string? address) {
        State = State with { SpaceId = spaceId, Address = address, PageId = null };
        ProfileId = profileId;
    }

    #endregion
}
