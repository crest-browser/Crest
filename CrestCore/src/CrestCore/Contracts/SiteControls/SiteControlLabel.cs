namespace CrestCore.Contracts;

/// Labels Site Controls supplies alongside the localized readings and actions.
public sealed class SiteControlLabel {
    #region Static Variables

    /// The name of the panel and its address-field button.
    public static readonly SiteControlLabel Controls = new(name: "controls", text: "Site Controls");

    /// The section listing what a site can use.
    public static readonly SiteControlLabel Permissions = new(name: "permissions", text: "Permissions");

    /// A permission and its selected decision, read together.
    public static readonly SiteControlLabel PermissionSelection = new(name: "permissionSelection", text: "%@: %@");

    /// The blocking row, as the Mac names the feature.
    public static readonly SiteControlLabel Blocking = new(name: "blocking", text: "Ads and trackers");

    /// The switch when the site is currently blocked.
    public static readonly SiteControlLabel TurnOffBlocking = new(name: "turnOffBlocking", text: "Turn Off Blocking on %@");

    /// The switch when the site is currently allowed.
    public static readonly SiteControlLabel TurnOnBlocking = new(name: "turnOnBlocking", text: "Turn On Blocking on %@");

    /// The action that opens the platform certificate viewer.
    public static readonly SiteControlLabel ReviewCertificate = new(name: "reviewCertificate", text: "Review Certificate");

    /// The name of the certificate beside the connection reading.
    public static readonly SiteControlLabel Certificate = new(name: "certificate", text: "Certificate");

    /// The lead address glyph for a secure site.
    public static readonly SiteControlLabel ConnectionSecure = new(name: "connectionSecure", text: "Connection Secure");

    /// The lead address glyph for a site whose connection is not secure.
    public static readonly SiteControlLabel ConnectionNotSecure = new(name: "connectionNotSecure", text: "Connection Not Secure");

    /// The connection reading while verified certificate details are unavailable.
    public static readonly SiteControlLabel ConnectionUnconfirmed = new(name: "connectionUnconfirmed", text: "Connection Details Unavailable");

    /// The native install action for an extension listing.
    public static readonly SiteControlLabel InstallExtension = new(name: "installExtension", text: "Install Extension…");

    /// Allows future pop-ups for the site.
    public static readonly SiteControlLabel Allow = new(name: "allow", text: "Allow");

    /// The specific action as read to assistive technology.
    public static readonly SiteControlLabel AllowPopups = new(name: "allowPopups", text: "Allow automatic pop-ups for %@");

    /// The scope and follow-up for a pop-up allowance.
    public static readonly SiteControlLabel AllowPopupsHint = new(name: "allowPopupsHint",
        text: "Saves this permission in the current Space. Retry the action on the site afterward");

    /// The notice and the button it opens, read together.
    public static readonly SiteControlLabel NoticeAndControls = new(name: "noticeAndControls", text: "%@. Site Controls");

    /// The provision for the page's native extension actions.
    public static readonly SiteControlLabel Extensions = new(name: "extensions", text: "Extensions");

    /// Opens the window's existing Extensions settings.
    public static readonly SiteControlLabel ManageExtensions = new(name: "manageExtensions", text: "Manage Extensions");

    /// The extension slot for a page with no actions.
    public static readonly SiteControlLabel NoExtensionActions = new(name: "noExtensionActions", text: "No extension actions for this page");

    /// Pins an extension from the engine's page actions.
    public static readonly SiteControlLabel PinExtension = new(name: "pinExtension", text: "Pin Extension");

    /// Unpins an extension from the engine's page actions.
    public static readonly SiteControlLabel UnpinExtension = new(name: "unpinExtension", text: "Unpin Extension");

    /// The address-field button while a permission request waits under it,
    /// as the Mac's `BrowserSiteControlTrigger` names it.
    public static readonly SiteControlLabel PermissionWaiting = new(name: "permissionWaiting",
        text: "Site Controls, permission request waiting");

    /// Every label in its stable wire order.
    public static IReadOnlyList<SiteControlLabel> All { get; } = [
        Controls, Permissions, PermissionSelection, Blocking, TurnOffBlocking, TurnOnBlocking, ReviewCertificate, Certificate,
        ConnectionSecure, ConnectionNotSecure, ConnectionUnconfirmed, InstallExtension, Allow, AllowPopups, AllowPopupsHint, NoticeAndControls,
        Extensions, ManageExtensions, NoExtensionActions, PinExtension, UnpinExtension, PermissionWaiting
    ];

    #endregion

    #region Variables

    /// The label's stable spelling.
    public string Name { get; }

    /// The localized text or format for this label.
    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private SiteControlLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    /// Reads a label by its stable spelling.
    public static SiteControlLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion
}
