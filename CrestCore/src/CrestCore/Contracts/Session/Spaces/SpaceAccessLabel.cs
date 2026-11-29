namespace CrestCore.Contracts;

/// The Space unlock failures BrowserSpaceAccessFailure shows on the Mac.
/// A label travels as its index in `All`, so `All` is append-only.
public sealed class SpaceAccessLabel {
    #region Static Variables

    /// Verifying the device's owner failed.
    public static readonly SpaceAccessLabel AuthenticationDenied = new(name: "authenticationDenied",
        text: "Authentication failed. Try again.");

    /// Verification could not complete.
    public static readonly SpaceAccessLabel AuthenticationUnavailable = new(name: "authenticationUnavailable",
        text: "Authentication didn’t complete. Try again.");

    /// Every label, in the order their wire tags count.
    public static IReadOnlyList<SpaceAccessLabel> All { get; } = [AuthenticationDenied, AuthenticationUnavailable];

    #endregion

    #region Variables

    /// The label's stored spelling, which names it at the wire boundary.
    public string Name { get; }

    /// The English words, which are also their catalog key.
    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private SpaceAccessLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    /// The label `name` spells, or null for one this build does not know.
    public static SpaceAccessLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion
}
