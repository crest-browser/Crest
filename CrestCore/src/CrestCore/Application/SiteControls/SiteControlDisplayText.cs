using System.Globalization;
using System.Text;

namespace CrestCore.Contracts;

/// Bounds and filters the page-supplied text that Site Controls displays.
internal sealed class SiteControlDisplayText {
    #region Static Variables

    /// The longest title or host displayed by the panel.
    private const int MaximumRunes = 256;

    #endregion

    #region Actions - Display

    /// Drops controls and formatting characters, including bidirectional controls.
    internal static string From(string value) {
        var safe = new StringBuilder();
        foreach (var rune in value.EnumerateRunes().Take(MaximumRunes)) {
            if (Rune.GetUnicodeCategory(rune) is UnicodeCategory.Control or UnicodeCategory.Format) continue;
            safe.Append(rune);
        }
        return safe.ToString().Trim();
    }

    #endregion
}
