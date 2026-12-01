namespace CrestCore.Application;

/// Wraps a profile's vault key. The caller owns and clears the plaintext key buffer.
internal interface ILoginVaultProtection {
    #region Variables

    bool IsAvailable { get; }

    #endregion

    #region Abstract Methods

    LoginVaultStatus Wrap(ReadOnlySpan<byte> key, ReadOnlySpan<byte> profile, out byte[] wrapped);
    LoginVaultStatus Unwrap(ReadOnlySpan<byte> wrapped, ReadOnlySpan<byte> profile, Span<byte> key);

    #endregion
}

internal sealed class UnavailableLoginVaultProtection : ILoginVaultProtection {
    #region Variables

    public bool IsAvailable => false;

    #endregion

    #region Actions - Protection

    public LoginVaultStatus Wrap(ReadOnlySpan<byte> key, ReadOnlySpan<byte> profile, out byte[] wrapped) {
        wrapped = [];
        return LoginVaultStatus.Unavailable;
    }

    public LoginVaultStatus Unwrap(ReadOnlySpan<byte> wrapped, ReadOnlySpan<byte> profile, Span<byte> key) =>
        LoginVaultStatus.Unavailable;

    #endregion
}
