using System.Collections.Concurrent;

using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class SessionStorage {
    #region Variables

    private LoginVault? hostedVault;
    private readonly ConcurrentDictionary<Guid, Guid> completedVaultDeletions = new();

    #endregion

    #region Actions - Vault deletion receipts

    /// The browser picks one root for the engine, session and vault. The
    /// receipt lives in the local checkpoint, which older cores preserve.
    internal (SessionState? Session, IReadOnlyList<VaultDeletionReceipt> Receipts) RegisterVaultRecovery(LoginVault vault) {
        lock (writing) {
            RequireOpen();
            hostedVault = vault;
            return (writtenSession, [.. written.Select(part => VaultDeletionReceipt.Decode(part.Key, part.Value))
                .OfType<VaultDeletionReceipt>()]);
        }
    }

    internal void CompletedVaultDeletion(Guid operation, Guid vault) => completedVaultDeletions[operation] = vault;

    internal void RetireVaultDeletion(VaultDeletionReceipt receipt) {
        lock (writing) {
            RequireOpen();
            connection.InTransaction(() => connection.Remove(receipt.Part));
            written.Remove(receipt.Part);
        }
    }

    /// Captures accepted deletions in the transaction that saves their first
    /// pending state. Ordinary finish removes a receipt with the session save
    /// only after vault maintenance succeeds.
    private void WriteVaultDeletionReceipts(SessionState session, List<(string Part, byte[] Data)> puts, List<string> removals) {
        if (hostedVault is not { } vault) return;
        var begun = session.SpaceDeletions.Where(deletion => writtenSession?.PendingDeletion(deletion.SpaceId)?.Id != deletion.Id).ToArray();
        if (begun.Length > 0 && vault.DeletionVaultId() is { } identity) {
            foreach (var deletion in begun) {
                var successorProfile = deletion.SuccessorId is { } successor ? session.Space(successor)?.ProfileId : null;
                if (deletion.SuccessorId.HasValue != successorProfile.HasValue)
                    throw new StorageException(StorageFailure.Damaged, "The credential vault's successor profile could not be verified.");
                var receipt = new VaultDeletionReceipt(deletion.Id, identity, deletion.SpaceId, deletion.ProfileId,
                    deletion.SuccessorId, successorProfile);
                AddIfChanged(puts, new StoragePart(receipt.Part), receipt.Encode());
            }
        }

        if (writtenSession is null || completedVaultDeletions.IsEmpty) return;
        foreach (var deletion in writtenSession.SpaceDeletions) {
            if (completedVaultDeletions.TryGetValue(deletion.Id, out var vaultId) && session.Space(deletion.SpaceId) is null) {
                string part = VaultDeletionReceipt.PartFor(deletion.Id);
                if (written.TryGetValue(part, out var bytes) && VaultDeletionReceipt.Decode(part, bytes)?.Vault == vaultId)
                    removals.Add(part);
            }
        }
    }

    private void ForgetCompletedVaultDeletions(SessionState session) {
        if (writtenSession is null || completedVaultDeletions.IsEmpty) return;
        foreach (var deletion in writtenSession.SpaceDeletions)
            if (session.PendingDeletion(deletion.SpaceId)?.Id != deletion.Id)
                _ = completedVaultDeletions.TryRemove(deletion.Id, out _);
    }

    #endregion
}
