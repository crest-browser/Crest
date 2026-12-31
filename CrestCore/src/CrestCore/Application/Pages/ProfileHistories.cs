using CrestCore.Contracts;

namespace CrestCore.Application;

/// The persistent tabs whose native history files may stay on this device.
/// Apple archives are per profile, so a Space leaving a group must not take
/// the other Spaces' files with it. Each host follows the same revision.
internal sealed class ProfileHistories {
    #region Variables

    private Dictionary<Guid, HashSet<Guid>> members = [];
    private TabHistoryMembership? membership;

    #endregion

    #region Actions - Pruning

    internal TabHistoryMembership? Since(long revision, NativeSessionAuthority workspace, SessionState session) {
        // Tab order and the move from the sidebar to the Archive do not
        // change membership. A lock can change it without editing a tab.
        var current = session.Spaces.GroupBy(space => space.ProfileId).ToDictionary(group => group.Key,
            group => group.SelectMany(space => TabHistories.Keeping(workspace, session, space)).ToHashSet());
        if (membership is null || !Matches(current)) {
            members = current;
            membership = new((membership?.Revision ?? 0) + 1,
                [.. current.Select(profile => new ProfileTabHistory(profile.Key, [.. profile.Value]))]);
        }
        return membership.Revision == revision ? null : membership;
    }

    private bool Matches(Dictionary<Guid, HashSet<Guid>> current) =>
        members.Count == current.Count && members.All(profile =>
            current.TryGetValue(profile.Key, out var tabs) && tabs.SetEquals(profile.Value));

    #endregion
}
