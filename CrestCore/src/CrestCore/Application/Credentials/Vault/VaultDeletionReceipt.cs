using CrestCore.Contracts;

namespace CrestCore.Application;

/// A deletion accepted by this stored workspace while it owned this vault.
/// Its versioned checkpoint part contains identities only.
internal sealed record VaultDeletionReceipt(Guid Operation, Guid Vault, Guid Space, Guid Profile, Guid? Successor, Guid? SuccessorProfile) {
    #region Static Variables

    private const string Prefix = "vault-space-deletion-v1.";
    private const int IdentityBytes = 16;

    #endregion

    #region Variables

    internal string Part => PartFor(Operation);

    #endregion

    #region Actions - Recovery

    internal bool SourceRemoved(SessionState session) => session.Space(Space) is null
        && session.PendingDeletion(Space) is null;

    internal bool CanReplay(SessionState session) => SourceRemoved(session) &&
        (Successor is not { } successor || session.Space(successor)?.ProfileId == SuccessorProfile);

    #endregion

    #region Actions - Checkpoint

    internal static string PartFor(Guid operation) => Prefix + operation.ToString("D");

    internal byte[] Encode() {
        var bytes = new byte[5 * IdentityBytes];
        Vault.TryWriteBytes(bytes.AsSpan(0, IdentityBytes));
        Space.TryWriteBytes(bytes.AsSpan(IdentityBytes, IdentityBytes));
        Profile.TryWriteBytes(bytes.AsSpan(2 * IdentityBytes, IdentityBytes));
        (Successor ?? Guid.Empty).TryWriteBytes(bytes.AsSpan(3 * IdentityBytes, IdentityBytes));
        (SuccessorProfile ?? Guid.Empty).TryWriteBytes(bytes.AsSpan(4 * IdentityBytes, IdentityBytes));
        return bytes;
    }

    internal static VaultDeletionReceipt? Decode(string part, ReadOnlySpan<byte> bytes) {
        if (!part.StartsWith(Prefix, StringComparison.Ordinal)
            || !Guid.TryParseExact(part.AsSpan(Prefix.Length), "D", out var operation) || operation == Guid.Empty
            || bytes.Length != 5 * IdentityBytes) return null;
        var vault = new Guid(bytes[..IdentityBytes]);
        var space = new Guid(bytes.Slice(IdentityBytes, IdentityBytes));
        var profile = new Guid(bytes.Slice(2 * IdentityBytes, IdentityBytes));
        var successor = new Guid(bytes.Slice(3 * IdentityBytes, IdentityBytes));
        var successorProfile = new Guid(bytes.Slice(4 * IdentityBytes, IdentityBytes));
        if (vault == Guid.Empty || space == Guid.Empty || profile == Guid.Empty || successor == space
            || (successor == Guid.Empty) != (successorProfile == Guid.Empty)) return null;
        return new(operation, vault, space, profile, successor == Guid.Empty ? null : successor,
            successorProfile == Guid.Empty ? null : successorProfile);
    }

    #endregion
}
