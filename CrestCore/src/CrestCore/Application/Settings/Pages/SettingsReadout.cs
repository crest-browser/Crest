using CrestCore.Contracts;

namespace CrestCore.Application;

/// How a Settings slider names its value, as the Mac's
/// `CrestSettingSliderReadout` does: the text for a value, and the interval
/// the text changes at, its own fact, so a slider's readouts are listed once
/// for every interval along its range and a value the person is dragging
/// reads as the entry nearest it.
internal sealed class SettingsReadout {
    #region Static Variables

    /// The decimal places a listed value keeps, so an interval such as 0.01
    /// lands exactly rather than a hair off.
    private const int ListedDigits = 9;

    /// A plain percentage of a fraction, in whole percents, as the Mac's
    /// `.percent` readout writes it.
    internal static readonly SettingsReadout Percent = new(interval: 0.01,
        text: value => new SettingsNumberText(value, NumberTextStyle.WholePercent));

    /// A length of time in steps of ten milliseconds whose zero is "Instant",
    /// as the Mac's `.milliseconds(zero: "Instant")` readout writes it.
    internal static readonly SettingsReadout Milliseconds = new(interval: 10,
        text: value => value <= 0
            ? new SettingsLabelText(SettingsLabel.Instant)
            : new SettingsCountText(SettingsLabel.Milliseconds, (int)Math.Round(value, MidpointRounding.AwayFromZero)));

    #endregion

    #region Variables

    /// The difference between two values whose readouts differ.
    internal double Interval { get; }

    private readonly Func<double, SettingsText> text;

    #endregion

    #region Constructors

    private SettingsReadout(double interval, Func<double, SettingsText> text) {
        Interval = interval;
        this.text = text;
    }

    #endregion

    #region Actions - Reading

    /// The readout of every value from `minimum` to `maximum`, one interval
    /// apart.
    internal IReadOnlyList<SettingsText> Along(double minimum, double maximum) {
        int last = (int)Math.Round((maximum - minimum) / Interval, MidpointRounding.AwayFromZero);
        return [.. Enumerable.Range(0, last + 1).Select(index => text(Listed(minimum, maximum, index)))];
    }

    /// The readout of `value`: that of the listed value nearest it, between
    /// `minimum` and `maximum`, half an interval rounding up.
    internal SettingsText Of(double value, double minimum, double maximum) {
        double held = Math.Clamp(double.IsFinite(value) ? value : minimum, minimum, maximum);
        int index = (int)Math.Round((held - minimum) / Interval, MidpointRounding.AwayFromZero);
        return text(Listed(minimum, maximum, index));
    }

    /// The listed value `index` intervals above `minimum`.
    private double Listed(double minimum, double maximum, int index) =>
        Math.Min(Math.Round(minimum + (index * Interval), ListedDigits), maximum);

    #endregion
}
