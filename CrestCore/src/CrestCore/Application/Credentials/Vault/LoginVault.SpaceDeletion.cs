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

    /// The caller has accepted the Space deletion and supplies its recorded successor.
    /// After a committed move or purge, a retry finds no rows under the old owner.
    internal LoginVaultStatus FinishSpaceDeletion(Guid owner, Guid? successor, bool successorExists,
        Guid? expectedVault = null, Action<Guid>? completed = null) {
        if (owner == Guid.Empty || successor == owner || successor == Guid.Empty) return LoginVaultStatus.BadRecord;
        var missing = expectedVault is null ? LoginVaultStatus.Success : LoginVaultStatus.Unavailable;
        Guid? vaultId = null;
        var status = AccessDatabase(create: false, ifMissing: missing, default, database => {
            int version = database.ReadUserVersion();
            if (version == 0 && database.IsEmptyVaultFile()) return missing;
            if (version != FileVersion) return LoginVaultStatus.Unavailable;
            vaultId = database.ReadLoginVaultId();
            if (expectedVault is not null && expectedVault != vaultId) return LoginVaultStatus.Unavailable;

            database.Execute("PRAGMA secure_delete = ON");
            if (successor is not { } destination) {
                // An explicit erasure includes damaged or unreadable rows and needs no key.
                database.RemoveVaultOwner(owner);
                return LoginVaultStatus.Success;
            }

            var first = database.ReadLoginBatch(owner, long.MinValue, HandoverBatchSize);
            if (first.Count == 0) return LoginVaultStatus.Success;
            if (!successorExists || !protection.IsAvailable || !AesGcm.IsSupported) return LoginVaultStatus.Unavailable;

            return Open(database, create: false, ifMissing: LoginVaultStatus.StaleRevision,
                (stored, cipher) => HandOver(stored, cipher, owner, destination, first));
        });
        if (status == LoginVaultStatus.Success && vaultId is { } id) completed?.Invoke(id);
        return status;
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
