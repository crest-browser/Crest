namespace CrestCore.Contracts;

/// Reversible totals for the whole app and each profile. A ledger full of
/// Int64 byte counts must still leave the exact remainder when a file stops.
internal struct DownloadTotals {
    #region Variables

    private Int128 received;
    private Int128 total;
    private int unknown;
    private int attention;

    internal int Count { get; private set; }
    internal int LiveCount { get; private set; }
    internal int Transferring { get; private set; }
    internal readonly bool IsTransferring => Transferring > 0;
    internal readonly bool NeedsAttention => attention > 0;
    internal readonly double? Progress => unknown > 0 ? null : Fraction((double)received, (double)total);

    #endregion

    #region Actions - Transfers

    internal static double? Fraction(double received, double total) =>
        total > 0 ? Math.Round(received / total * 100, MidpointRounding.AwayFromZero) / 100 : null;

    #endregion

    #region Mutators

    internal void Include(DownloadState item, int direction) {
        Count += direction;
        if (item.Phase.NeedsAttention) attention += direction;
        if (item.Phase.IsLive) LiveCount += direction;
        if (!item.Phase.IsTransferring) return;
        Transferring += direction;
        if (item.Telemetry.TotalBytes is { } size) total += (Int128)direction * size;
        else unknown += direction;
        received += (Int128)direction * item.Telemetry.BytesReceived;
    }

    #endregion
}
