namespace CrestCore.Contracts;

/// What a host reads itself for the rows of a Settings page whose surfaces it
/// draws, sent to the page beside the core's answer. A page carries one
/// reading for each such surface it shows, wherever the core places the row.
[PagePayload]
public sealed record SettingsPageReadings(IReadOnlyList<SettingsReading> Readings);

/// One thing a host reads for a Settings page. The page takes every case
/// through its performer, so a case added here fails to compile until the page
/// shows it.
[ContractUnion(HasPerformer = true)]
public abstract record SettingsReading;

/// Whether Crest is the default browser, as the system says.
public sealed record DefaultBrowserSettingsReading(DefaultBrowserStatusPage Status) : SettingsReading;

/// How a picture-in-picture window is framed on this device, over the look of
/// the Space it previews. A `Revision` above the last one asks the page to
/// bring the preview into view.
public sealed record PictureInPictureSettingsReading(double Border, double Radius, PaintedLook? Space, int Revision) : SettingsReading;

/// The running build, with the app's icon as base64 PNG data.
public sealed record AppIdentitySettingsReading(string Version, string Build, string Identifier, string Icon) : SettingsReading;

/// The shown Space's accent, and the one the person picked instead, if any.
public sealed record AppearanceAccentSettingsReading(BrandColor Space, BrandColor? Custom) : SettingsReading;

/// Whether Tidy is on and can be turned on here, and what it says of itself.
public sealed record TabTidyingSettingsReading(bool Checked, bool Enabled, string Text) : SettingsReading;

/// The palette's sections and the search providers this device keeps, and the
/// workspace whose preferences hold them.
public sealed record SearchSettingsReading(Guid WorkspaceId, PalettePreferences Palette, SearchCatalogChanged Catalog) : SettingsReading;

/// Where a Space's downloads go. The system folder picker keeps its bookmark
/// on the host, so only the folder's display name is here.
public sealed record SpaceDownloadsSettingsReading(Guid SpaceId, string? FolderName, string? FolderError) : SettingsReading;

/// The lock method this device offers and the saved decisions visible in the
/// authorized Space.
public sealed record SpacePrivacySettingsReading(string LockTitle, bool RequiresAuthentication, bool Updating,
    IReadOnlyList<SitePermissionRecordState> Records) : SettingsReading;
