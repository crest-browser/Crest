namespace CrestCore.Application;

/// The version a release shows, such as `0.11.92`, read as dotted
/// nonnegative decimal numbers and ordered number by number, as the Mac's
/// `String.compare(_:options: .numeric)` orders the versions its updater
/// compares: `1.10` follows `1.9`, and `2.0.1` follows `2.0`. Any number of
/// digits orders correctly, since numbers compare by their digits rather
/// than as integers that could overflow. Text of another shape, or longer
/// than a version ever is, reads as no version, so it never orders.
internal sealed class DisplayedVersion : IComparable<DisplayedVersion> {
    #region Static Variables

    /// The longest text read as a version: far beyond any release's, short
    /// enough that a feed's text costs nothing to compare.
    private const int MaximumLength = 64;

    #endregion

    #region Variables

    /// Each number, with its leading zeros taken off, so equal numbers spell the same digits.
    private readonly IReadOnlyList<string> numbers;

    #endregion

    #region Constructors

    private DisplayedVersion(IReadOnlyList<string> numbers) {
        this.numbers = numbers;
    }

    #endregion

    #region Actions - Reading

    /// The version `text` spells, around any surrounding white space, or
    /// null when it is missing or spells none.
    public static DisplayedVersion? Read(string? text) {
        string trimmed = text?.Trim() ?? "";
        if (trimmed.Length is 0 or > MaximumLength) return null;
        var parts = trimmed.Split('.');
        if (parts.Any(part => part.Length == 0 || !part.All(char.IsAsciiDigit))) return null;
        return new([.. parts.Select(part => part.TrimStart('0') is { Length: > 0 } digits ? digits : "0")]);
    }

    #endregion

    #region Actions - Ordering

    /// Orders number by number; where one version's numbers run out first,
    /// the one with more numbers follows, as the Mac's numeric comparison
    /// orders `2.0.1` after `2.0`.
    public int CompareTo(DisplayedVersion? other) {
        if (other is null) return 1;
        foreach (var (mine, theirs) in numbers.Zip(other.numbers)) {
            int order = mine.Length != theirs.Length
                ? mine.Length.CompareTo(theirs.Length)
                : string.CompareOrdinal(mine, theirs);
            if (order != 0) return Math.Sign(order);
        }
        return numbers.Count.CompareTo(other.numbers.Count);
    }

    /// Whether `offered` is a version that does not follow `running`, where
    /// both spell one: the stale or sideways offer the Mac's updater refuses.
    /// Where either spells none, nothing here refuses it.
    public static bool Regresses(string? offered, string? running) =>
        Read(offered) is { } offeredVersion && Read(running) is { } runningVersion &&
        offeredVersion.CompareTo(runningVersion) <= 0;

    #endregion
}
