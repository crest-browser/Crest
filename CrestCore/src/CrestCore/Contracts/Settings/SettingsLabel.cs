namespace CrestCore.Contracts;

/// The words a Settings page shows beside what its own fixed sets name, such
/// as a slider's readout. Each member's `Text` is the Mac's String Catalog key
/// for the same words, `%lld` standing for a count, so both platforms read one
/// translation. A label travels as its index in `All`, so `All` is
/// append-only.
public sealed class SettingsLabel {
    #region Static Variables

    /// A length of time that is none at all, as `CrestSettingSliderReadout.milliseconds(zero:)` names it.
    public static readonly SettingsLabel Instant = new(name: "instant", text: "Instant");

    /// A length of time in milliseconds, as `CrestSettingSliderReadout.milliseconds(zero:)` writes it.
    public static readonly SettingsLabel Milliseconds = new(name: "milliseconds", text: "%lld ms");

    public static IReadOnlyList<SettingsLabel> All { get; } = [Instant, Milliseconds];

    #endregion

    #region Variables

    public string Name { get; }

    /// The English words, which are also their catalog key.
    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private SettingsLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    public static SettingsLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion
}
