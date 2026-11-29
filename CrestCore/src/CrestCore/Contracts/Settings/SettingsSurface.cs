namespace CrestCore.Contracts;

/// A Settings row the platform draws by hand, because what it shows comes from
/// the system or changes faster than a page is asked for: the default browser
/// status, the downloaded translation languages, the picture-in-picture
/// preview, Tidy, the sidebar's widgets and the link routes. Each platform draws every member
/// through its visitor, so a member added here fails to compile until each
/// platform draws it. A surface travels as its index in `All`, so `All` is
/// append-only.
[HasVisitor]
public sealed class SettingsSurface {
    #region Static Variables

    /// Whether Crest is the default browser, checked again on request, and
    /// the platform's way to make it so.
    public static readonly SettingsSurface DefaultBrowser = new(name: "defaultBrowser");

    /// The languages the system has downloaded, each with the language it
    /// translates into without being asked, and the system's way to download
    /// more.
    public static readonly SettingsSurface TranslationLanguages = new(name: "translationLanguages");

    /// A picture-in-picture window as this device's appearance draws one.
    public static readonly SettingsSurface PictureInPicturePreview = new(name: "pictureInPicturePreview");

    /// Whether the sidebar offers Tidy, which can be turned on only where the
    /// system's model runs, with what Tidy is downloading or why it cannot run.
    public static readonly SettingsSurface TabTidying = new(name: "tabTidying");

    /// The sidebar widgets the platform registers, each turned on or off.
    public static readonly SettingsSurface SidebarWidgets = new(name: "sidebarWidgets");

    /// The routes that send matching links from other apps to a Space, each
    /// edited in place, moved or removed, and the way to add one.
    public static readonly SettingsSurface LinkRoutes = new(name: "linkRoutes");

    public static IReadOnlyList<SettingsSurface> All { get; } =
        [DefaultBrowser, TranslationLanguages, PictureInPicturePreview, TabTidying, SidebarWidgets, LinkRoutes];

    #endregion

    #region Variables

    public string Name { get; }

    #endregion

    #region Constructors

    private SettingsSurface(string name) {
        Name = name;
    }

    #endregion

    #region Actions - Lookup

    public static SettingsSurface? Named(string? name) => All.FirstOrDefault(surface => surface.Name == name);

    #endregion
}
