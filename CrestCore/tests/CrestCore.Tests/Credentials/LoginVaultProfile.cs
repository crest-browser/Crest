using System.Security.Cryptography;

using CrestCore.Application;

namespace CrestCore.Tests;

/// A disposable synthetic profile. The test protection is deliberately
/// independent of the profile binding so the vault must authenticate it itself.
internal sealed class LoginVaultProfile : IDisposable {
    #region Variables

    private readonly TestProtection protection = new();
    internal string Root { get; } = Directory.CreateTempSubdirectory("crest-login-vault-").FullName;
    internal string FilePath => Path.Combine(Root, LoginVault.FileName);
    internal LoginVault Vault { get; }

    #endregion

    #region Constructors

    internal LoginVaultProfile() => Vault = Reopen();

    #endregion

    #region Actions - Vault

    internal LoginVault Reopen() => new(Root, protection);

    internal SqliteConnection Connect() => SqliteConnection.Open(FilePath, Sqlite.OpenReadWrite);

    public void Dispose() => Directory.Delete(Root, recursive: true);

    #endregion

    #region Types

    private sealed class TestProtection : ILoginVaultProtection {
        #region Static Variables

        private const int NonceBytes = 12;
        private const int TagBytes = 16;
        private static readonly byte[] WrappingKey = SHA256.HashData("synthetic vault test protector"u8);

        #endregion

        #region Variables

        public bool IsAvailable => true;

        #endregion

        #region Actions - Protection

        public LoginVaultStatus Wrap(ReadOnlySpan<byte> key, ReadOnlySpan<byte> profile, out byte[] wrapped) {
            wrapped = new byte[NonceBytes + TagBytes + key.Length];
            var nonce = wrapped.AsSpan(0, NonceBytes);
            RandomNumberGenerator.Fill(nonce);
            using var cipher = new AesGcm(WrappingKey, TagBytes);
            cipher.Encrypt(nonce, key, wrapped.AsSpan(NonceBytes + TagBytes), wrapped.AsSpan(NonceBytes, TagBytes));
            return LoginVaultStatus.Success;
        }

        public LoginVaultStatus Unwrap(ReadOnlySpan<byte> wrapped, ReadOnlySpan<byte> profile, Span<byte> key) {
            if (wrapped.Length != NonceBytes + TagBytes + key.Length) return LoginVaultStatus.BadRecord;
            using var cipher = new AesGcm(WrappingKey, TagBytes);
            try {
                cipher.Decrypt(wrapped[..NonceBytes], wrapped[(NonceBytes + TagBytes)..], wrapped.Slice(NonceBytes, TagBytes), key);
                return LoginVaultStatus.Success;
            } catch (AuthenticationTagMismatchException) {
                return LoginVaultStatus.BadRecord;
            }
        }

        #endregion
    }

    #endregion
}
