using System.Security.Cryptography;

namespace CrestCore.Application;

internal sealed partial class LoginVault {
    #region Actions - Space deletion

    /// The caller has accepted the Space deletion and supplies its recorded successor.
    /// After a committed move or purge, a retry finds no rows under the old owner.
    internal LoginVaultStatus FinishSpaceDeletion(Guid owner, Guid? successor, bool successorExists) {
        if (owner == Guid.Empty || successor == owner || successor == Guid.Empty) return LoginVaultStatus.BadRecord;
        return AccessDatabase(create: false, ifMissing: LoginVaultStatus.Success, default, database => {
            int version = database.ReadUserVersion();
            if (version == 0 && database.IsEmptyVaultFile()) return LoginVaultStatus.Success;
            if (version != FileVersion) return LoginVaultStatus.Unavailable;

            database.Execute("PRAGMA secure_delete = ON");
            if (successor is not { } destination) {
                // An explicit erasure includes damaged or unreadable rows and needs no key.
                database.RemoveVaultOwner(owner);
                return LoginVaultStatus.Success;
            }

            var revisions = new List<LoginVaultRevision>();
            var status = VisitRows(database, [owner], row => { revisions.Add(row.Version); return true; }, default);
            if (status != LoginVaultStatus.Success || revisions.Count == 0) return status;
            if (!successorExists || !protection.IsAvailable || !AesGcm.IsSupported) return LoginVaultStatus.Unavailable;
            if (!ValidSelection(revisions) || revisions.Any(revision => revision.Owner != owner)) return LoginVaultStatus.BadRecord;

            return Open(database, create: false, ifMissing: LoginVaultStatus.StaleRevision,
                (stored, cipher) => Move(stored, cipher, revisions, destination));
        });
    }

    #endregion
}
