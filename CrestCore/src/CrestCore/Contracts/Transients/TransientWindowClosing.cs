namespace CrestCore.Contracts;

/// Why a Quick Window or a Peek closed. A reason travels as its index in
/// `All`, so `All` is append-only.
public sealed class TransientWindowClosing {
    #region Static Variables

    /// The person closed it.
    public static readonly TransientWindowClosing Dismissed = new(name: "dismissed", archivesPage: true);

    /// Nobody used it for as long as the person's archive choice allows.
    public static readonly TransientWindowClosing Unused = new(name: "unused", archivesPage: true);

    /// Its page became a tab, or with no address to keep, the window only
    /// went to the Space the person chose.
    public static readonly TransientWindowClosing Kept = new(name: "kept", archivesPage: false);

    /// Its page closed itself, as a sign-in window's does once it is done, or
    /// its engine closed it.
    public static readonly TransientWindowClosing PageClosed = new(name: "pageClosed", archivesPage: false);

    /// The tab a Peek covers, or the Space either one browses, is gone,
    /// or the tab put its page away.
    public static readonly TransientWindowClosing SourceGone = new(name: "sourceGone", archivesPage: false);

    /// Another one opened in its place.
    public static readonly TransientWindowClosing Replaced = new(name: "replaced", archivesPage: true);

    public static IReadOnlyList<TransientWindowClosing> All { get; } = [Dismissed, Unused, Kept, PageClosed, SourceGone, Replaced];

    #endregion

    #region Variables

    public string Name { get; }

    /// Whether a Quick Window that closes for this reason leaves its page in
    /// its Space's archive, where the person finds it again.
    internal bool ArchivesPage { get; }

    #endregion

    #region Constructors

    private TransientWindowClosing(string name, bool archivesPage) {
        Name = name;
        ArchivesPage = archivesPage;
    }

    #endregion

    #region Actions - Lookup

    public static TransientWindowClosing? Named(string? name) => All.FirstOrDefault(reason => reason.Name == name);

    #endregion
}
