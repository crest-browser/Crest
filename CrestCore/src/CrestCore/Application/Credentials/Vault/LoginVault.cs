using System.Security.Cryptography;
using System.Text;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// A profile-local SQLite file. Each operation unwraps the key for one
/// transaction. An immediate transaction serializes revision checks across
/// connections and processes.
internal sealed class LoginVault {
    #region Static Variables

    internal const string FileName = "login-vault.sqlite";
    internal const int MaximumWrappedKeyBytes = 16 * 1024;
    internal const int MaximumRecordsPerSpace = 4_096;
    internal const int FileVersion = 1;
    private const int UserDpapi = 1;

    #endregion

    #region Variables

    private readonly string path;
    private readonly byte[] profile;
    private readonly ILoginVaultProtection protection;

    #endregion

    #region Constructors

    internal LoginVault(string profileRoot, ILoginVaultProtection protection) {
        if (!Path.IsPathFullyQualified(profileRoot)) throw new ArgumentException("The vault needs a host-owned profile root.");
        string root = Path.TrimEndingDirectorySeparator(Path.GetFullPath(profileRoot));
        path = Path.Combine(root, FileName);
        profile = SHA256.HashData(Encoding.UTF8.GetBytes(root));
        this.protection = protection;
    }

    #endregion

    #region Actions - Inventory

    internal LoginVaultInventory Inventory(IReadOnlyList<Guid> owners, CancellationToken cancellation = default) {
        var entries = new List<LoginVaultEntry>();
        var status = Visit(owners, entry => {
            entries.Add(entry);
            return true;
        }, cancellation);
        return new(status, status == LoginVaultStatus.Success ? entries.AsReadOnly() : []);
    }

    /// Walks the selected owners in order, without keeping a plaintext index.
    /// A descriptor-less entry marks a row that could not be authenticated or read.
    internal LoginVaultStatus Visit(IReadOnlyList<Guid> owners, Func<LoginVaultEntry, bool> visit,
        CancellationToken cancellation) =>
        Access(write: false, create: false, ifMissing: LoginVaultStatus.Success, cancellation,
            (database, cipher) => Visit(database, cipher, owners, visit, cancellation));

    internal LoginVaultStatus Read(LoginVaultRevision version, OpenLogin consume, CancellationToken cancellation = default) {
        if (!ValidRevision(version)) return LoginVaultStatus.BadRecord;
        return Access(write: false, create: false, ifMissing: LoginVaultStatus.StaleRevision, cancellation, (database, cipher) =>
            database.ReadLoginRow(version.Id) is { } row && row.Version == version
                ? cipher.OpenLogin(row, consume) : LoginVaultStatus.StaleRevision);
    }

    private static LoginVaultStatus Visit(SqliteConnection database, LoginVaultCipher cipher, IReadOnlyList<Guid> owners,
        Func<LoginVaultEntry, bool> visit, CancellationToken cancellation) {
        foreach (var owner in owners) {
            int count = 0;
            bool finished = database.VisitLoginRows(owner, row => {
                cancellation.ThrowIfCancellationRequested();
                if (++count > MaximumRecordsPerSpace) return false;
                LoginVaultDescriptor? readable = null;
                _ = cipher.OpenLogin(row, (descriptor, _) => {
                    readable = descriptor;
                    return LoginVaultStatus.Success;
                });
                return visit(new(row.Version, readable));
            });
            if (!finished) return count > MaximumRecordsPerSpace ? LoginVaultStatus.Unavailable : LoginVaultStatus.Success;
        }
        return LoginVaultStatus.Success;
    }

    #endregion

    #region Mutators

    internal LoginVaultWrite Create(Guid owner, LoginVaultDescriptor descriptor, ReadOnlyMemory<byte> password,
        CancellationToken cancellation = default) =>
        Create(owner, descriptor, password, [], cancellation);

    /// Commits a first page save only while no login for the canonical origin
    /// names this account in the Space's group. The check and insert share a transaction.
    internal LoginVaultWrite Create(Guid owner, LoginVaultDescriptor descriptor, ReadOnlyMemory<byte> password,
        IReadOnlyList<Guid> checkOwners, CancellationToken cancellation) {
        if (owner == Guid.Empty || !descriptor.IsValid || !LoginVaultCipher.ValidPassword(password.Span))
            return new(LoginVaultStatus.BadRecord);
        var created = new LoginVaultRevision(Guid.NewGuid(), owner, 1);
        var status = Access(write: true, create: true, ifMissing: LoginVaultStatus.Unavailable, cancellation, (database, cipher) => {
            bool match = false;
            var scanned = Visit(database, cipher, checkOwners, entry => !(match = Matches(entry, descriptor)), cancellation);
            if (scanned != LoginVaultStatus.Success) return scanned;
            if (match || database.ReadLoginRow(created.Id) is not null) return LoginVaultStatus.StaleRevision;
            if (!database.CanAddLogin(owner)) return LoginVaultStatus.Unavailable;
            database.AddLogin(created, cipher.SealLogin(created, descriptor, password.Span));
            return LoginVaultStatus.Success;
        });
        return new(status, status == LoginVaultStatus.Success ? created : null);
    }

    internal static bool Matches(LoginVaultEntry entry, LoginVaultDescriptor candidate) =>
        candidate.Username.Length > 0 && entry.Descriptor is { } saved && saved.Origin.Fills(candidate.Origin)
        && CredentialRecord.Matching(candidate.Username, [saved.Account(entry.Version.Id)]) is not null;

    internal LoginVaultWrite Update(LoginVaultRevision expected, LoginVaultDescriptor descriptor, ReadOnlyMemory<byte> password,
        CancellationToken cancellation = default) {
        if (!descriptor.IsValid || !LoginVaultCipher.ValidPassword(password.Span)) return new(LoginVaultStatus.BadRecord);
        return Replace(expected, expected.Owner, (database, cipher, next) =>
            database.ReplaceLogin(next, cipher.SealLogin(next, descriptor, password.Span)), cancellation);
    }

    internal LoginVaultWrite Move(LoginVaultRevision expected, Guid destination, CancellationToken cancellation = default) =>
        Replace(expected, destination, replace: null, cancellation);

    private LoginVaultWrite Replace(LoginVaultRevision expected, Guid owner,
        Action<SqliteConnection, LoginVaultCipher, LoginVaultRevision>? replace, CancellationToken cancellation) {
        if (!ValidRevision(expected) || owner == Guid.Empty || expected.Revision == long.MaxValue)
            return new(LoginVaultStatus.BadRecord);
        var next = expected with { Owner = owner, Revision = expected.Revision + 1 };
        var status = Access(write: true, create: false, ifMissing: LoginVaultStatus.StaleRevision, cancellation, (database, cipher) => {
            if (database.ReadLoginRow(expected.Id) is not { } row || row.Version != expected) return LoginVaultStatus.StaleRevision;
            if (owner != expected.Owner && !database.CanAddLogin(owner)) return LoginVaultStatus.Unavailable;
            return cipher.OpenLogin(row, (descriptor, password) => {
                if (replace is null) database.ReplaceLogin(next, cipher.SealLogin(next, descriptor, password));
                else replace(database, cipher, next);
                return LoginVaultStatus.Success;
            });
        });
        return new(status, status == LoginVaultStatus.Success ? next : null);
    }

    /// Explicit removal also works for an unreadable record after the caller
    /// has presented it for recovery. There is no automatic deletion.
    internal LoginVaultStatus Delete(LoginVaultRevision expected, CancellationToken cancellation = default) {
        if (!ValidRevision(expected)) return LoginVaultStatus.BadRecord;
        return Access(write: true, create: false, ifMissing: LoginVaultStatus.StaleRevision, cancellation, (database, _) => {
            if (database.ReadLoginRow(expected.Id)?.Version != expected) return LoginVaultStatus.StaleRevision;
            database.RemoveLogin(expected.Id);
            return LoginVaultStatus.Success;
        });
    }

    private static bool ValidRevision(LoginVaultRevision version) =>
        version.Id != Guid.Empty && version.Owner != Guid.Empty && version.Revision > 0;

    #endregion

    #region Actions - Opening

    private LoginVaultStatus Access(bool write, bool create, LoginVaultStatus ifMissing, CancellationToken cancellation,
        Func<SqliteConnection, LoginVaultCipher, LoginVaultStatus> body) {
        if (cancellation.IsCancellationRequested) return LoginVaultStatus.Cancelled;
        if (!protection.IsAvailable || !AesGcm.IsSupported) return LoginVaultStatus.Unavailable;
        try {
            var attributes = Attributes();
            if (attributes is null && !create) return ifMissing;
            if ((attributes & (FileAttributes.Directory | FileAttributes.ReparsePoint)) is { } flags && flags != 0)
                return LoginVaultStatus.Unavailable;
            using var database = SqliteConnection.Open(path, Sqlite.OpenReadWrite | (create ? Sqlite.OpenCreate : 0));
            database.Execute("PRAGMA trusted_schema = OFF; PRAGMA synchronous = FULL;");
            LoginVaultStatus status = LoginVaultStatus.Unavailable;
            database.InTransaction(() => {
                cancellation.ThrowIfCancellationRequested();
                status = Open(database, create, ifMissing, body);
                // On a cancelled write SQLite rolls back both schema and rows.
                if (write) cancellation.ThrowIfCancellationRequested();
            });
            return status;
        } catch (OperationCanceledException) when (cancellation.IsCancellationRequested) {
            return LoginVaultStatus.Cancelled;
        } catch (StorageException failure) {
            return failure.Reason == StorageFailure.Damaged ? LoginVaultStatus.BadRecord : LoginVaultStatus.Unavailable;
        } catch (Exception failure) when (failure is CryptographicException or DllNotFoundException or EntryPointNotFoundException
            or IOException or UnauthorizedAccessException) {
            return LoginVaultStatus.Unavailable;
        }
    }

    private FileAttributes? Attributes() {
        try {
            return File.GetAttributes(path);
        } catch (FileNotFoundException) {
            return null;
        }
    }

    private LoginVaultStatus Open(SqliteConnection database, bool create, LoginVaultStatus ifMissing,
        Func<SqliteConnection, LoginVaultCipher, LoginVaultStatus> body) {
        Span<byte> key = stackalloc byte[LoginVaultCipher.KeyBytes];
        try {
            int version = database.ReadUserVersion();
            if (version == 0 && database.IsEmptyVaultFile()) {
                if (!create) return ifMissing;
                RandomNumberGenerator.Fill(key);
                var wrapped = protection.Wrap(key, profile, out var protectedKey);
                if (wrapped != LoginVaultStatus.Success) return wrapped;
                if (protectedKey.Length is 0 or > MaximumWrappedKeyBytes) return LoginVaultStatus.Unavailable;
                var id = Guid.NewGuid();
                using var newKey = new AesGcm(key, LoginVaultCipher.TagBytes);
                CryptographicOperations.ZeroMemory(key);
                var initialized = new LoginVaultCipher(newKey, profile, id);
                database.CreateLoginVault(new(id, UserDpapi, protectedKey, initialized.SealKeyCheck(UserDpapi)));
                return body(database, initialized);
            }
            if (version != FileVersion) return LoginVaultStatus.Unavailable;
            if (database.ReadLoginVault() is not { } header || header.Id == Guid.Empty || header.WrappedKey.Length == 0)
                return LoginVaultStatus.BadRecord;
            if (header.Wrapping != UserDpapi) return LoginVaultStatus.Unavailable;
            var unwrapped = protection.Unwrap(header.WrappedKey, profile, key);
            if (unwrapped != LoginVaultStatus.Success) return unwrapped;
            using var aes = new AesGcm(key, LoginVaultCipher.TagBytes);
            CryptographicOperations.ZeroMemory(key);
            var cipher = new LoginVaultCipher(aes, profile, header.Id);
            return cipher.OpensKeyCheck(header) ? body(database, cipher) : LoginVaultStatus.BadRecord;
        } finally {
            CryptographicOperations.ZeroMemory(key);
        }
    }

    #endregion
}
