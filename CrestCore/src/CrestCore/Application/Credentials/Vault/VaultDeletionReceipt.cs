using CrestCore.Contracts;

namespace CrestCore.Application;

/// A deletion accepted by this stored workspace while it owned this vault.
/// Its versioned checkpoint part contains identities only.
internal sealed record VaultDeletionReceipt(Guid Operation, Guid Vault, Guid Space, Guid Profile, Guid? Successor, Guid? SuccessorProfile,
    Guid? BrowsingProfile = null, Guid? SuccessorOwnProfile = null) {
    #region Static Variables

    private const string Prefix = "vault-space-deletion-v1.";
    private const int IdentityBytes = 16;

    #endregion

    #region Variables

    internal string Part => PartFor(Operation);
    internal bool HadVault => Vault != Guid.Empty;

    #endregion

    #region Actions - Recovery

    internal bool MatchesPending(SessionState session, SpaceDeletionState deletion) =>
        Operation == deletion.Id && Space == deletion.SpaceId && Profile == deletion.ProfileId
        && Successor == deletion.SuccessorId && session.Space(Space) is { } source && source.OwnProfileId == Profile
        && (BrowsingProfile is null || source.ProfileId == BrowsingProfile)
        && HasRecordedSuccessor(session);

    internal bool SourceRemoved(SessionState session) => session.Space(Space) is null && session.PendingDeletion(Space) is null;

    internal bool HasRecordedSuccessor(SessionState session) => Successor is not { } successor
        || (session.Space(successor) is { } space && space.ProfileId == SuccessorProfile
            && (SuccessorOwnProfile is null || space.OwnProfileId == SuccessorOwnProfile));

    // A primary hands over the group's browsing profile. Earlier receipts
    // recorded it only at the destination, so another handover can still
    // corroborate it. An earlier erasure has only the Space's own profile.
    internal bool LeadsTo(VaultDeletionReceipt next) =>
        Successor == next.Space && (!HadVault || Vault == next.Vault)
        && (SuccessorOwnProfile is null || SuccessorOwnProfile == next.Profile)
        && SuccessorProfile == (next.BrowsingProfile ?? next.SuccessorProfile ?? next.Profile);

    #endregion

    #region Actions - Checkpoint

    internal static string PartFor(Guid operation) => Prefix + operation.ToString("D");

    internal byte[] Encode() {
        var bytes = new byte[(BrowsingProfile is null ? 5 : 7) * IdentityBytes];
        Vault.TryWriteBytes(bytes.AsSpan(0, IdentityBytes));
        Space.TryWriteBytes(bytes.AsSpan(IdentityBytes, IdentityBytes));
        Profile.TryWriteBytes(bytes.AsSpan(2 * IdentityBytes, IdentityBytes));
        (Successor ?? Guid.Empty).TryWriteBytes(bytes.AsSpan(3 * IdentityBytes, IdentityBytes));
        (SuccessorProfile ?? Guid.Empty).TryWriteBytes(bytes.AsSpan(4 * IdentityBytes, IdentityBytes));
        if (BrowsingProfile is { } browsing) {
            browsing.TryWriteBytes(bytes.AsSpan(5 * IdentityBytes, IdentityBytes));
            (SuccessorOwnProfile ?? Guid.Empty).TryWriteBytes(bytes.AsSpan(6 * IdentityBytes, IdentityBytes));
        }
        return bytes;
    }

    internal static VaultDeletionReceipt? Decode(string part, ReadOnlySpan<byte> bytes) {
        if (!part.StartsWith(Prefix, StringComparison.Ordinal)
            || !Guid.TryParseExact(part.AsSpan(Prefix.Length), "D", out var operation) || operation == Guid.Empty
            || (bytes.Length != 5 * IdentityBytes && bytes.Length != 7 * IdentityBytes)) return null;
        var vault = new Guid(bytes[..IdentityBytes]);
        var space = new Guid(bytes.Slice(IdentityBytes, IdentityBytes));
        var profile = new Guid(bytes.Slice(2 * IdentityBytes, IdentityBytes));
        var successor = new Guid(bytes.Slice(3 * IdentityBytes, IdentityBytes));
        var successorProfile = new Guid(bytes.Slice(4 * IdentityBytes, IdentityBytes));
        if (space == Guid.Empty || profile == Guid.Empty || successor == space
            || (successor == Guid.Empty) != (successorProfile == Guid.Empty)) return null;
        var destination = successor == Guid.Empty ? (Guid?)null : successor;
        var destinationProfile = successorProfile == Guid.Empty ? (Guid?)null : successorProfile;
        if (bytes.Length == 5 * IdentityBytes) return vault == Guid.Empty
            ? null : new(operation, vault, space, profile, destination, destinationProfile);

        var browsing = new Guid(bytes.Slice(5 * IdentityBytes, IdentityBytes));
        var successorOwn = new Guid(bytes.Slice(6 * IdentityBytes, IdentityBytes));
        if (browsing == Guid.Empty || (successor == Guid.Empty) != (successorOwn == Guid.Empty)
            || (destinationProfile is { } shared && shared != browsing)) return null;
        return new(operation, vault, space, profile, destination, destinationProfile, browsing,
            successorOwn == Guid.Empty ? null : successorOwn);
    }

    #endregion
}
