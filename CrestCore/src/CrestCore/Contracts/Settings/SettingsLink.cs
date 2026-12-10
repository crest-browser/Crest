using System.Text;

using CrestCore.Domain;

namespace CrestCore.Contracts;

/// A link to a place in Settings, spelled
/// `crest://preferences/<page>[/<section>][#<item>]`: `<page>` is a
/// `SettingsDestination.Name`, `<section>` a `SettingsSection.Name` and
/// `<item>` a `SettingsItem.Name`. A null `Destination` opens Settings at its
/// default; a null `Section` or `Item` opens the page at its top. A link only
/// shows a setting; it never changes one.
public sealed record SettingsLink(SettingsDestination? Destination, SettingsSection? Section, SettingsItem? Item) {
    #region Static Variables

    /// The host every settings link names after `crest://`.
    public const string Host = "preferences";

    #endregion

    #region Variables

    /// The canonical spelling of the link, which `Read` reads back. A section
    /// or item without a page is left out, as `Read` drops it.
    public string Address {
        get {
            var address = new StringBuilder($"{AddressResolution.CrestPrefix}{Host}");
            if (Destination is null) return address.ToString();
            address.Append('/').Append(Destination.Name);
            if (Section is not null) address.Append('/').Append(Section.Name);
            if (Item is not null) address.Append('#').Append(Item.Name);
            return address.ToString();
        }
    }

    #endregion

    #region Actions - Reading

    /// The settings link `address` spells, or null when it is not one: another
    /// scheme or host, user info, a port, a query, an empty path segment or
    /// more than two. The scheme and host match in any case; the names match
    /// exactly. An unknown page gives a null `Destination`, and with it the
    /// section and item are dropped. An unknown section or item drops both,
    /// so the link opens its page at the top rather than somewhere near.
    public static SettingsLink? Read(string? address) {
        if (string.IsNullOrEmpty(address) || !Uri.TryCreate(address, UriKind.Absolute, out var uri)) return null;
        if (!string.Equals(uri.Scheme, AddressResolution.CrestScheme, StringComparison.OrdinalIgnoreCase)
            || !string.Equals(uri.Host, Host, StringComparison.OrdinalIgnoreCase)
            || uri.UserInfo.Length > 0 || !uri.IsDefaultPort || uri.Query.Length > 0) return null;
        string path = uri.AbsolutePath.StartsWith('/') ? uri.AbsolutePath[1..] : uri.AbsolutePath;
        if (path.EndsWith('/')) path = path[..^1];
        string[] segments = path.Length == 0 ? [] : path.Split('/');
        if (segments.Length > 2 || segments.Any(segment => segment.Length == 0)) return null;
        var destination = segments.Length > 0 ? SettingsDestination.Named(Uri.UnescapeDataString(segments[0])) : null;
        if (destination is null) return new(null, null, null);
        var section = segments.Length > 1 ? SettingsSection.Named(Uri.UnescapeDataString(segments[1])) : null;
        string fragment = uri.Fragment.StartsWith('#') ? uri.Fragment[1..] : uri.Fragment;
        var item = fragment.Length > 0 ? SettingsItem.Named(Uri.UnescapeDataString(fragment)) : null;
        bool namesUnknown = (segments.Length > 1 && section is null) || (fragment.Length > 0 && item is null);
        return namesUnknown ? new(destination, null, null) : new(destination, section, item);
    }

    #endregion
}
