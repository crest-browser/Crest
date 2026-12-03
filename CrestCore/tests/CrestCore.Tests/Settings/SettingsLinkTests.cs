using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// Settings links: reading `crest://preferences/<page>[/<section>][#<item>]`
/// into a typed link, writing it back canonically, and refusing or degrading
/// addresses that don't name a place in Settings.
public sealed class SettingsLinkTests {
    #region Actions - Round Trip

    [Fact]
    public void PageSectionAndItemReadIntoALinkThatWritesTheSameAddress() {
        const string address = "crest://preferences/lookAndFeel/addressField#cleansCopiedLinks";

        var link = SettingsLink.Read(address);

        Assert.Equal(new SettingsLink(SettingsDestination.LookAndFeel, SettingsSection.AddressField,
            SettingsItem.CleansCopiedLinks), link);
        Assert.Equal(address, link!.Address);
    }

    [Theory]
    [InlineData("crest://preferences", "crest://preferences")]
    [InlineData("crest://preferences/", "crest://preferences")]
    [InlineData("crest://preferences/privacy", "crest://preferences/privacy")]
    [InlineData("crest://preferences/privacy/", "crest://preferences/privacy")]
    [InlineData("crest://preferences/privacy#", "crest://preferences/privacy")]
    [InlineData("CREST://Preferences/lookAndFeel/addressField", "crest://preferences/lookAndFeel/addressField")]
    public void SchemeAndHostMatchInAnyCaseAndAddressIsCanonical(string address, string canonical) {
        Assert.Equal(canonical, SettingsLink.Read(address)?.Address);
    }

    #endregion

    #region Actions - Degrading

    [Fact]
    public void UnknownPageOpensSettingsAtItsDefault() {
        Assert.Equal(new SettingsLink(null, null, null),
            SettingsLink.Read("crest://preferences/nowhere/addressField#cleansCopiedLinks"));
    }

    [Fact]
    public void UnknownSectionOrItemOpensThePageAtItsTop() {
        Assert.Equal(new SettingsLink(SettingsDestination.LookAndFeel, null, null),
            SettingsLink.Read("crest://preferences/lookAndFeel/nowhere#nothing"));
        Assert.Equal(new SettingsLink(SettingsDestination.LookAndFeel, null, null),
            SettingsLink.Read("crest://preferences/lookAndFeel/addressField#nothing"));
        Assert.Equal(new SettingsLink(SettingsDestination.LookAndFeel, null, null),
            SettingsLink.Read("crest://preferences/lookAndFeel/nowhere#cleansCopiedLinks"));
        Assert.Equal(new SettingsLink(SettingsDestination.LookAndFeel, SettingsSection.AddressField, null),
            SettingsLink.Read("crest://preferences/lookAndFeel/addressField"));
    }

    [Fact]
    public void NamesMatchExactly() {
        Assert.Equal(new SettingsLink(null, null, null), SettingsLink.Read("crest://preferences/lookandfeel"));
        Assert.Equal(new SettingsLink(SettingsDestination.LookAndFeel, null, null),
            SettingsLink.Read("crest://preferences/lookAndFeel/AddressField#CleansCopiedLinks"));
    }

    #endregion

    #region Actions - Refusing

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("preferences/privacy")]
    [InlineData("https://preferences/privacy")]
    [InlineData("crest://settings/privacy")]
    [InlineData("crest://flags/")]
    [InlineData("crest://open?url=https%3A%2F%2Fexample.com")]
    [InlineData("crest://user@preferences/privacy")]
    [InlineData("crest://preferences:8080/privacy")]
    [InlineData("crest://preferences/privacy?value=on")]
    [InlineData("crest://preferences/lookAndFeel/addressField/extra")]
    [InlineData("crest://preferences//addressField")]
    public void AddressesThatAreNotSettingsLinksAreRefused(string? address) {
        Assert.Null(SettingsLink.Read(address));
    }

    #endregion
}
