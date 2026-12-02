using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The settings link another app handed Crest, or null when Crest refuses the
/// address.
public sealed record SettingsLinkVerdict(SettingsLink? Link);

#endregion

/// Whether another app may hand Crest an address as a settings link,
/// `crest://preferences/<page>[/<section>][#<item>]`. Only the `preferences`
/// host is accepted; every other `crest://` address, such as `crest://open`,
/// `crest://settings` or `crest://flags`, is refused, so another app cannot
/// steer Crest at engine pages. Unlike `ExternalWebLink`, it takes the whole
/// address rather than the scheme and host the platform's parser reported,
/// because the page, section and row come from the path and fragment. It
/// reads no state, so a host may ask it without an app.
public sealed record ExternalSettingsLink(string? Address) : StandaloneQuery<SettingsLinkVerdict> {
    #region Variables

    /// The settings link `Address` reads as, or null when it is not one.
    internal SettingsLink? Link => SettingsLink.Read(Address);

    #endregion

    #region Actions - Answering

    internal override SettingsLinkVerdict Answer(StandaloneContext context) => new(Link);

    #endregion
}
