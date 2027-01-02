using CrestCore.Application;

namespace CrestCore.Contracts;

/// Why a sync is asked for, which decides whether one is worth it.
///
/// An occasion travels as its index in `All`, so `All` is append-only.
public sealed class CloudSyncOccasion {
    #region Static Variables

    /// The least time between two syncs on return, so moving back and forth
    /// between apps never queues sync after sync.
    private static readonly TimeSpan ReturnInterval = TimeSpan.FromSeconds(60);

    /// The person asked.
    public static readonly CloudSyncOccasion Asked = new(name: "asked", isWorthIt: _ => true);
    /// The app is leaving the screen and the system may suspend it: only what
    /// waits to be sent is worth the little time there is.
    public static readonly CloudSyncOccasion Leaving = new(name: "leaving", isWorthIt: control => control.PendingUploads() > 0);
    /// The app is back on the screen, where other devices may have sent
    /// something meanwhile.
    public static readonly CloudSyncOccasion Returning = new(name: "returning", isWorthIt: control => {
        if (control.Clock.Now - control.LastReturnAt < ReturnInterval) return false;
        control.LastReturnAt = control.Clock.Now;
        return true;
    });

    public static IReadOnlyList<CloudSyncOccasion> All { get; } = [Asked, Leaving, Returning];

    #endregion

    #region Variables

    public string Name { get; }

    private readonly Func<CloudSyncControl, bool> isWorthIt;

    #endregion

    #region Constructors

    private CloudSyncOccasion(string name, Func<CloudSyncControl, bool> isWorthIt) {
        Name = name;
        this.isWorthIt = isWorthIt;
    }

    #endregion

    #region Actions - Sync

    /// Whether `control` syncs for it now. The control holds its lock.
    internal bool IsWorthIt(CloudSyncControl control) => isWorthIt(control);

    #endregion
}
