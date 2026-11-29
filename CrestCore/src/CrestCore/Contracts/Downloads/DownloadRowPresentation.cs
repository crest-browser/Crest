using System.Globalization;

namespace CrestCore.Contracts;

/// What one download row shows, resolved from its record and platform
/// capabilities: file kind, phase icon and tone, formatted transfer status and
/// metrics, accessibility summary, and the actions and finished-file
/// destinations it offers. Matches the Mac's `BrowserDownloadRowPresentation`
/// and `BrowserUtilityDownloadRow`.
public sealed record DownloadRowPresentation(
    DownloadState Download,
    DownloadFileKind FileKind,
    string? PhaseSymbol,
    StatusTone? PhaseTone,
    string StatusText,
    string PrimaryText,
    string? SecondaryText,
    bool PrimaryNeedsAttention,
    bool SecondaryNeedsAttention,
    bool AllowsInlineLayout,
    string AccessibilitySummary,
    DownloadRowAction? SecondaryAction,
    DownloadRowAction PrimaryAction,
    IReadOnlyList<DownloadDestination> FinishedDestinations,
    DownloadDestination? PrimaryDestination,
    bool CanRemove) {
    #region Static Variables

    /// The narrowest row that keeps the transfer metrics and secondary line on
    /// one line, matching `BrowserDownloadRowPresentation.inlineMinimumWidth`.
    public const double InlineMinimumWidth = 360;

    private static readonly string[] ByteUnits = ["bytes", "KB", "MB", "GB", "TB"];

    #endregion

    #region Variables

    [Localized]
    public string PausedLabel => "Paused";

    #endregion

    #region Actions - Presentation

    /// Resolves what a row shows for `download` on `platform`.
    internal static DownloadRowPresentation Of(DownloadState download, DevicePlatform platform) {
        ArgumentNullException.ThrowIfNull(download);
        ArgumentNullException.ThrowIfNull(platform);

        var phase = download.Phase;
        var telemetry = download.Telemetry;
        int unitBase = platform.ByteUnitBase;
        bool isActivelyDownloading = phase.IsTransferring && !telemetry.IsPaused;
        string statusText = phase.IsTransferring && telemetry.IsPaused ? "Paused" : StatusOf(download);
        bool showsMetrics = telemetry.BytesReceived > 0 || telemetry.TotalBytes is not null || phase.IsComplete;
        bool showsStatusBeside = showsMetrics && !isActivelyDownloading;

        string? rate = isActivelyDownloading && telemetry.BytesPerSecond is { } bps and > 0
            ? $"{FormatBytes((long)Math.Round(bps, MidpointRounding.AwayFromZero), unitBase)}/s"
            : null;
        string? remaining = isActivelyDownloading && telemetry.EstimatedTimeRemaining is { } eta
            ? $"{FormatRemaining(eta)} remaining"
            : null;

        string primaryText = !showsMetrics
            ? statusText
            : telemetry.TotalBytes is not { } totalBytes
                ? $"{FormatBytes(telemetry.BytesReceived, unitBase)} downloaded"
                : $"{FormatBytes(telemetry.BytesReceived, unitBase)} of {FormatBytes(totalBytes, unitBase)} · {(int)Math.Round(download.Progress * 100, MidpointRounding.AwayFromZero)}%";

        string? secondaryText = rate is not null && remaining is not null
            ? $"{rate} · {remaining}"
            : rate ?? remaining ?? (showsStatusBeside ? statusText : null);

        string accessibilitySummary = BuildAccessibilitySummary(download, statusText, showsMetrics, rate, remaining, unitBase);
        bool isFinished = phase.IsComplete && download.Destination is not null;
        var secondaryAction = download.CanPause ? DownloadRowAction.Pause
            : download.CanResume ? DownloadRowAction.Resume
            : null;

        return new(
            download,
            DownloadFileKind.ForFilename(download.Filename),
            phase.Symbol,
            phase.IconTone,
            statusText,
            primaryText,
            secondaryText,
            PrimaryNeedsAttention: !showsMetrics && phase.NeedsAttention,
            SecondaryNeedsAttention: secondaryText is not null && rate is null && remaining is null && phase.NeedsAttention,
            AllowsInlineLayout: secondaryText is not null && !phase.NeedsAttention,
            accessibilitySummary,
            secondaryAction,
            phase.PrimaryAction,
            isFinished ? platform.DownloadDestinations : [],
            isFinished ? platform.PrimaryDownloadDestination : null,
            CanRemove: !phase.IsLive);
    }

    /// The phase's title, or for a phase without one, why the record stopped
    /// in its localized words, else its own message. Matches
    /// `BrowserDownloadRowPresentation.status(of:)`.
    internal static string StatusOf(DownloadState download) =>
        download.Phase.Title ?? download.Failure?.Message ?? download.Message ?? "";

    /// Formats a byte count using `unitBase` (1000 on Apple platforms, 1024 on Windows).
    internal static string FormatBytes(long value, int unitBase) {
        double size = Math.Max(value, 0L);
        int unit = 0;
        while (size >= unitBase && unit < ByteUnits.Length - 1) {
            size /= unitBase;
            unit++;
        }
        if (unit == 0) {
            long count = (long)size;
            return $"{count.ToString(CultureInfo.InvariantCulture)} {(count == 1 ? "byte" : "bytes")}";
        }
        string formatted = size >= 100
            ? Math.Round(size, MidpointRounding.AwayFromZero).ToString("0", CultureInfo.InvariantCulture)
            : size.ToString("0.0", CultureInfo.InvariantCulture);
        return $"{formatted} {ByteUnits[unit]}";
    }

    /// Formats remaining seconds in up to two abbreviated units: `45 sec`, `2 min`, `1 hr 5 min`.
    internal static string FormatRemaining(double seconds) {
        if (seconds < 60) return $"{Math.Max(1, (int)Math.Round(seconds, MidpointRounding.AwayFromZero))} sec";
        int totalMinutes = (int)Math.Round(seconds / 60.0, MidpointRounding.AwayFromZero);
        if (totalMinutes < 60) return $"{totalMinutes} min";
        int hours = totalMinutes / 60;
        int minutes = totalMinutes % 60;
        return minutes > 0 ? $"{hours} hr {minutes} min" : $"{hours} hr";
    }

    private static string BuildAccessibilitySummary(DownloadState download, string statusText, bool showsMetrics,
        string? rate, string? remaining, int unitBase) {
        var parts = new List<string>(4);
        if (statusText.Length > 0) parts.Add(statusText);
        if (showsMetrics) {
            string received = FormatBytes(download.Telemetry.BytesReceived, unitBase);
            parts.Add(download.Telemetry.TotalBytes is { } totalBytes
                ? $"{received} of {FormatBytes(totalBytes, unitBase)}, {(int)Math.Round(download.Progress * 100, MidpointRounding.AwayFromZero)}%"
                : $"{received} downloaded");
        }
        if (rate is not null && download.Telemetry.BytesPerSecond is { } bps) {
            string spokenRate = FormatBytes((long)Math.Round(bps, MidpointRounding.AwayFromZero), unitBase);
            parts.Add($"{spokenRate} per second");
        }
        if (remaining is not null) parts.Add(remaining);
        return string.Join(", ", parts);
    }

    #endregion
}
