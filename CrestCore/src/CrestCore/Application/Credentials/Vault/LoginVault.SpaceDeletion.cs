using System.Security.Cryptography;

using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class LoginVault {
    #region Static Variables

    private const int HandoverBatchSize = 64;

    #endregion

    #region Actions - Space deletion

    /// An absent or empty vault owes no receipt. An existing vault whose
    /// identity cannot be read must keep the deletion from being accepted.
    internal Guid? DeletionVaultId() {
        Guid? id = null;
        var status = AccessDatabase(create: false, ifMissing: LoginVaultStatus.Success, default, database => {
            int version = database.ReadUserVersion();
            if (version == 0 && database.IsEmptyVaultFile()) return LoginVaultStatus.Success;
            if (version != FileVersion) return LoginVaultStatus.Unavailable;
            id = database.ReadLoginVaultId();
            return id is { } vault && vault != Guid.Empty ? LoginVaultStatus.Success : LoginVaultStatus.BadRecord;
        });
        if (status != LoginVaultStatus.Success)
            throw new StorageException(status == LoginVaultStatus.BadRecord ? StorageFailure.Damaged : StorageFailure.Unavailable,
                "The credential vault's identity could not be verified.");
        return id;
    }

    /// Finishes a verified sequence in predecessor order. The vault identity
    /// check and every owner change share one immediate transaction. A retry
    /// after commit finds no rows under the former owners.
    internal LoginVaultStatus FinishSpaceDeletions(IReadOnlyList<VaultDeletionReceipt> receipts) {
        // A receipt captured before the vault existed only waives its own operation.
        var deletions = receipts.Where(receipt => receipt.HadVault).ToArray();
        if (deletions.Length == 0) return LoginVaultStatus.Success;
        return AccessDatabase(create: false, ifMissing: LoginVaultStatus.Unavailable, default, database => {
            if (database.ReadUserVersion() != FileVersion || database.ReadLoginVaultId() is not { } vaultId
                || deletions.Any(deletion => deletion.Vault != vaultId))
                return LoginVaultStatus.Unavailable;

            database.Execute("PRAGMA secure_delete = ON");
            if (deletions[^1].Successor is null) {
                // An explicit erasure includes damaged or unreadable rows and needs no key.
                foreach (var deletion in deletions) database.RemoveVaultOwner(deletion.Space);
                return LoginVaultStatus.Success;
            }

            foreach (var deletion in deletions) {
                var first = database.ReadLoginBatch(deletion.Space, long.MinValue, HandoverBatchSize);
                if (first.Count == 0) continue;
                if (!protection.IsAvailable || !AesGcm.IsSupported) return LoginVaultStatus.Unavailable;
                var status = Open(database, create: false, ifMissing: LoginVaultStatus.StaleRevision,
                    (stored, cipher) => HandOver(stored, cipher, deletion.Space, deletion.Successor!.Value, first));
                if (status != LoginVaultStatus.Success) return status;
            }
            return LoginVaultStatus.Success;
        });
    }

    /// Succession conserves the number of records in the vault. It can exceed
    /// the destination's admission limit, including in an already-pending chain.
    /// A refused row rolls back the whole handover across all batches.
    private static LoginVaultStatus HandOver(SqliteConnection database, LoginVaultCipher cipher, Guid owner,
        Guid destination, List<(long Position, LoginVaultRow Row)> batch) {
        while (batch.Count > 0) {
            foreach (var (_, row) in batch) {
                var version = row.Version;
                if (!ValidRevision(version) || version.Owner != owner || version.Revision == long.MaxValue)
                    return LoginVaultStatus.BadRecord;
                var next = version with { Owner = destination, Revision = version.Revision + 1 };
                var status = cipher.OpenLogin(row, (descriptor, password) => {
                    database.ReplaceLogin(next, cipher.SealLogin(next, descriptor, password));
                    return LoginVaultStatus.Success;
                });
                if (status != LoginVaultStatus.Success) return status;
            }
            batch = database.ReadLoginBatch(owner, batch[^1].Position, HandoverBatchSize);
        }
        return LoginVaultStatus.Success;
    }

    #endregion
}
