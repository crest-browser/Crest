namespace CrestCore.Contracts;

/// What a sync engine does next in an exchange with the cloud, as the core
/// decides after each one it finished.
///
/// A move travels as its index in `All`, so `All` is append-only.
public sealed class SyncMove {
    #region Types

    /// An engine makes each move with different work, so the one place that
    /// makes a move switches over its kind.
    public enum Kinds {
        Download,
        DownloadEverything,
        Upload,
        Pause,
        Finish
    }

    #endregion

    #region Static Variables

    /// Hands the core everything that changed in the cloud since the engine's
    /// bookmark, with `TakeCloudArrivals`.
    public static readonly SyncMove Download = new(Kinds.Download, name: "download");
    /// Hands the core every record the cloud holds, with `TakeWholeCloud`.
    public static readonly SyncMove DownloadEverything = new(Kinds.DownloadEverything, name: "downloadEverything");
    /// Sends what `OfferUploads` answers until it offers nothing more, which
    /// ends the turn, not always the uploads.
    public static readonly SyncMove Upload = new(Kinds.Upload, name: "upload");
    /// Nothing moves until the person chose which copy to keep.
    public static readonly SyncMove Pause = new(Kinds.Pause, name: "pause");
    /// The exchange is over, and it worked.
    public static readonly SyncMove Finish = new(Kinds.Finish, name: "finish");

    public static IReadOnlyList<SyncMove> All { get; } = [Download, DownloadEverything, Upload, Pause, Finish];

    #endregion

    #region Variables

    public Kinds Kind { get; }
    public string Name { get; }

    #endregion

    #region Constructors

    private SyncMove(Kinds kind, string name) {
        Kind = kind;
        Name = name;
    }

    #endregion
}
