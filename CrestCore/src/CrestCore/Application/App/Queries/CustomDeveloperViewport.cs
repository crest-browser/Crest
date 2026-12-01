using System.Globalization;

using CrestCore.Application;

namespace CrestCore.Contracts;

/// Validates the fields of BrowserDeveloperCustomViewportFields against the preview surface.
public sealed record CustomDeveloperViewport(string Width, string Height, DeveloperViewportSize Available)
    : Query<CustomDeveloperViewportReading> {
    #region Actions - Answering

    internal override CustomDeveloperViewportReading Answer(CrestApp app) => new(Parse());

    internal DeveloperViewportSize? Parse() {
        if (!int.TryParse(Width, NumberStyles.Integer, CultureInfo.InvariantCulture, out var width)
            || !int.TryParse(Height, NumberStyles.Integer, CultureInfo.InvariantCulture, out var height))
            return null;
        var size = new DeveloperViewportSize(width, height);
        return size.IsValid && size.Fits(Available) ? size : null;
    }

    #endregion
}

/// The typed size, if the entered dimensions can be shown.
public sealed record CustomDeveloperViewportReading(DeveloperViewportSize? Size);
