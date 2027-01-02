using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// This device's site permission choices. The device store keeps the
/// persistent session's choices, and only on a device with a file; every other
/// Space's choices (private, seeded, or one no attached session holds) live in
/// memory until the process ends. A borrowed workspace shows its owner's
/// Space, so its choices are the owner's. A Space's lock comes from the
/// session that holds it; a Space no session holds has no lock of its own.
/// The Spaces of a group share one session, so they share their choices; see
/// `SitePermissionLedger`.
internal sealed partial class Device {
    #region Variables

    /// The persistent session's choices, which the device store keeps.
    private readonly SitePermissionLedger keptPermissions = new();
    internal SitePermissionLedger KeptPermissions => keptPermissions;
    /// Every other Space's choices, which live as long as the process.
    private readonly SitePermissionLedger passingPermissions = new();
    internal SitePermissionLedger PassingPermissions => passingPermissions;

    #endregion

    #region Actions - Site permission intents

    /// Runs one site permission intent, publishing each Space it changed.
    public void Handle(SitePermissionIntent intent, CoreTurn turn) => intent.Apply(this, turn);

    #endregion

    #region Actions - Site permission queries

    public SitePermissionAnswer Answer(SiteDecision question) {
        ArgumentNullException.ThrowIfNull(question);
        var (keeps, locked) = ChoiceScope(question.SpaceId);
        var group = PermissionGroups()(question.SpaceId);
        lock (gate)
            return new((keeps ? keptPermissions : passingPermissions).Decision(group, question.Origin, question.Permission,
                question.Detail, locked));
    }

    /// The details of `permission` whose own Allow (`grants`) or Block a
    /// Space keeps at `origin` and that decide their requests, as Site
    /// Controls shows them.
    internal IReadOnlyList<string> DecidingDetails(Guid spaceId, SiteOrigin origin, SitePermission permission, bool grants) {
        var (keeps, locked) = ChoiceScope(spaceId);
        var group = PermissionGroups()(spaceId);
        lock (gate) return (keeps ? keptPermissions : passingPermissions).DecidingDetails(group, origin, permission, grants, locked);
    }

    public SitePermissionAnswer Answer(CaptureDecision question) {
        ArgumentNullException.ThrowIfNull(question);
        var (keeps, locked) = ChoiceScope(question.SpaceId);
        var group = PermissionGroups()(question.SpaceId);
        lock (gate)
            return new((keeps ? keptPermissions : passingPermissions).MediaDecision(group, question.Origin, question.Media, locked));
    }

    /// What Space `spaceId`'s choices say about `permission` at `origin`. A
    /// capture request respects a block on either device it asks for, and a
    /// combined grant answers for each device.
    internal SitePermissionDecision Decision(Guid spaceId, SiteOrigin origin, SitePermission permission) =>
        (permission.IsMedia
            ? Answer(new CaptureDecision(spaceId, origin, permission))
            : Answer(new SiteDecision(spaceId, origin, permission, Detail: null))).Decision;

    #endregion

    #region Actions - Choice scope

    /// Whether the device store keeps `spaceId`'s site permission and engine
    /// choices, and whether this process holds no grant to show the Space. The persistent session is
    /// asked first, since a borrowed workspace holds its Space too. Called
    /// without the device lock, since it reads the sessions.
    internal (bool Keeps, bool Locked) ChoiceScope(Guid spaceId) {
        Guid? persistent;
        KeyValuePair<Guid, NativeSessionAuthority>[] attached;
        lock (gate) {
            persistent = persistentWorkspace;
            attached = [.. workspaces.OrderByDescending(entry => entry.Key == persistent)];
        }
        foreach (var (workspaceId, authority) in attached) {
            if (authority.Current.Space(spaceId) is not { } space) continue;
            return (storage is not null && workspaceId == persistent, authority.IsLocked(space));
        }
        return (false, false);
    }

    /// The Spaces whose choices answer for each Space: the Spaces of its group
    /// that stay, the one that keeps the group's records first, or the Space
    /// alone. Read now from the attached sessions, the persistent one first,
    /// so it is called without the device lock.
    internal Func<Guid, IReadOnlyList<Guid>> PermissionGroups() {
        KeyValuePair<Guid, NativeSessionAuthority>[] attached;
        lock (gate) attached = [.. workspaces.OrderByDescending(entry => entry.Key == persistentWorkspace)];
        var groups = new Dictionary<Guid, IReadOnlyList<Guid>>();
        foreach (var (_, authority) in attached)
            foreach (var group in authority.Current.Groups.Where(group => group.SubSpaces.Count > 0)) {
                IReadOnlyList<Guid> members = [.. group.Members.Select(member => member.Id)];
                foreach (var member in members) groups.TryAdd(member, members);
            }
        return space => groups.GetValueOrDefault(space) ?? [space];
    }

    /// Whether `spaceId` is a private window's Space. Called without the
    /// device lock, since it reads the sessions.
    internal bool IsPrivate(Guid spaceId) {
        NativeSessionAuthority[] attached;
        lock (gate)
            attached = [.. workspaces.Values];
        return attached.Any(authority => authority.IsPrivateBrowsing && authority.Current.Space(spaceId) is not null);
    }

    /// Publishes each Space `outcome` touched, and every other Space of its
    /// group as `groups` gives it, with the choices that answer for it now.
    /// The caller holds the device lock.
    internal void PublishPermissions(SitePermissionOutcome outcome, ChangeFeed changes, Func<Guid, IReadOnlyList<Guid>> groups) {
        foreach (var touched in outcome.Changes.GroupBy(change => groups(change.Space)[0])) {
            var members = groups(touched.Key);
            var records = PermissionRecords(members);
            SitePermissionScope[] scopes = [.. touched.Select(change => change.Scope).Distinct()];
            foreach (var space in members) changes.Publish(new SitePermissionsChanged(space, records, scopes));
        }
    }

    /// Reset All only needs to know whether a choice exists. As when listing them,
    /// resolve group membership before acquiring the device lock.
    internal bool HasPermissionRecords(Guid spaceId) {
        var group = PermissionGroups()(spaceId);
        lock (gate) return keptPermissions.HasRecords(group) || passingPermissions.HasRecords(group);
    }

    /// The choices that answer for `group`, in the order the settings list
    /// them. The caller holds the device lock.
    internal IReadOnlyList<SitePermissionRecordState> PermissionRecords(IReadOnlyList<Guid> group) =>
        [.. keptPermissions.ChoicesFor(group).Concat(passingPermissions.ChoicesFor(group)).Order(SitePermissionRecordOrder.Instance)
            .Select(record => record.State)];

    /// A change of membership can change the sites a Space lists even when
    /// neither ledger changed. Publish the new list, including an empty one,
    /// for the groups that gained or lost members. A reorder changes nothing.
    /// The caller holds the device lock.
    private void RefreshPermissionGroups(SessionState previous, SpaceGroupsChanged current, List<Change> changes) {
        var before = previous.Groups.Where(group => group.SubSpaces.Count > 0)
            .SelectMany(group => group.Members.Select(member => (member.Id, group)))
            .ToDictionary(entry => entry.Id, entry => entry.group);
        foreach (var group in current.Groups) {
            var prior = before.GetValueOrDefault(group.PrimaryId);
            if (prior is null && group.Members.Count == 1) continue;
            if (prior is not null && prior.SubSpaces.Count + 1 == group.Members.Count
                && group.Members.All(member => ReferenceEquals(before.GetValueOrDefault(member.SpaceId), prior))) continue;
            Guid[] members = [.. group.Members.Select(member => member.SpaceId)];
            var records = PermissionRecords(members);
            foreach (var member in members) changes.Add(new SitePermissionsChanged(member, records, []));
        }
    }

    /// `spaceId` joined a group: where the group
    /// chose for a site already, its choice stands. Called without the device
    /// lock, since it reads the sessions.
    internal void ShareSitePermissions(Guid spaceId) {
        var groups = PermissionGroups();
        Revise(groups, ledger => ledger.Joining(spaceId, groups(spaceId)));
    }

    /// The Space `successor` names keeps the choices `from`, a primary whose
    /// deletion began, kept for the group it took over. Called without the
    /// device lock, since it reads the sessions.
    internal void HandOverSitePermissions(Guid from, Guid successor) =>
        Revise(PermissionGroups(), ledger => ledger.HandingOver(from, successor));

    /// A removed Space keeps no choice of its own. Called without the device
    /// lock, since it reads the sessions.
    internal void ForgetSitePermissions(Guid spaceId) =>
        Revise(PermissionGroups(), ledger => ledger.ResetSpace([spaceId]));

    /// Announce a join or deletion's ledger changes alongside its session
    /// changes so the final answers replace any pending membership refresh.
    private void Revise(Func<Guid, IReadOnlyList<Guid>> groups, Func<SitePermissionLedger, SitePermissionOutcome> revise) {
        var changes = new ChangeFeed();
        lock (gate) {
            var kept = revise(keptPermissions);
            var passing = revise(passingPermissions);
            if (kept.PersistenceChanged) storage?.EnqueueDevice(Records());
            PublishPermissions(new(kept.PersistenceChanged, [.. kept.Changes.Concat(passing.Changes).Distinct()]), changes, groups);
        }
        foreach (var change in changes.Published) announce(change);
    }

    #endregion
}
