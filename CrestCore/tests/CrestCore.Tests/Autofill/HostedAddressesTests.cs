using System.Text.Json;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    #region Actions - Hosted addresses

    [Fact]
    public void NativeAddressCaptureNeedsTrustedInputAndFillsOnlyTheCurrentSectionAcrossSpaces() {
        using var host = new LoginPageTestHost(WorkspaceKind.Persistent);
        var management = new LoginManagement(host.App, host.Profile.Vault, host.Window);
        var addresses = new HostedAddressSession(host.App, host.Profile.Vault, host.Window, management);
        var submitted = host.OpenPage(host.Space, VaultLoginOrigin);
        var body = """
            {
                "version": 2, "event": "username", "trusted": true, "formID": "form-1", "readingID": 1,
                "fields": [
                    { "index": 0, "type": "text", "autocomplete": "shipping given-name", "visible": true, "entered": true },
                    { "index": 1, "type": "text", "autocomplete": "shipping address-line1", "visible": true, "entered": true },
                    { "index": 2, "type": "text", "autocomplete": "shipping address-level2", "visible": true, "entered": true },
                    { "index": 3, "type": "select", "autocomplete": "shipping country", "visible": true,
                        "options": [{ "value": "region-1", "text": "United States" }] },
                    { "index": 4, "type": "text", "autocomplete": "billing given-name", "visible": true },
                    { "index": 5, "type": "text", "autocomplete": "billing address-line1", "visible": true },
                    { "index": 6, "type": "text", "autocomplete": "billing address-level2", "visible": true }
                ],
                "values": { "0": "Fixture", "1": "41 Invented Walk", "2": "Example City", "3": "region-1" },
                "submission": { "trigger": "submit", "inForm": true, "label": "Continue" }
            }
            """u8.ToArray();
        using var json = JsonDocument.Parse(body);
        var report = new LoginPageReport(json.RootElement, body);
        var facts = Assert.IsType<CredentialFormFacts>(report.Facts(submitted.Frame));
        Assert.False(addresses.Capture(submitted with { HasTrustedInput = false }, facts, report));
        Assert.True(addresses.Capture(submitted, facts, report));
        var previous = Assert.IsType<Guid>(addresses.SaveOffer(submitted));
        var newDocument = host.Navigate(submitted, VaultLoginOrigin, "after-address-submit");
        var save = Assert.IsType<Guid>(addresses.SaveOffer(newDocument));
        Assert.NotEqual(previous, save);
        Assert.Equal(LoginVaultStatus.StaleRevision, addresses.Save(newDocument, previous, dismiss: false));
        Assert.Equal(LoginVaultStatus.Success, addresses.Save(newDocument, save, dismiss: false));
        Assert.False(addresses.Capture(newDocument, facts, report));

        var other = host.OpenPage(host.OtherSpace, VaultLoginOrigin);
        var focus = facts with { Event = CredentialCaptureEvent.Focus, FocusedField = 3 };
        var target = Assert.IsType<LoginFormTarget>(report.Target);
        Assert.Empty(addresses.OfferFill(other with { HasPrivateCredentialChannel = false }, target, focus));
        var offered = Assert.Single(addresses.OfferFill(other, target, focus));
        Assert.Equal(LoginVaultStatus.StaleRevision, addresses.Fill(other with { HasTrustedInput = false }, offered.Handle,
            (_, _, _) => throw new InvalidOperationException("Untrusted choice reached the address sink.")));
        offered = Assert.Single(addresses.OfferFill(other, target, focus));
        Assert.Equal(LoginVaultStatus.Success, addresses.Fill(other, offered.Handle, (form, focused, values) => {
            Assert.Equal(target, form);
            Assert.Equal(3, focused);
            Assert.Equal(new[] { 0, 1, 2, 3 }, values.Select(value => value.Field));
            Assert.Equal("region-1", values[3].Value);
            return LoginVaultStatus.Success;
        }));
        using var hidden = new LoginPageTestHost(WorkspaceKind.Private);
        var privateAddresses = new HostedAddressSession(hidden.App, host.Profile.Vault, hidden.Window,
            new(hidden.App, host.Profile.Vault, hidden.Window));
        var privatePage = hidden.OpenPage(hidden.Space, VaultLoginOrigin);
        Assert.Empty(privateAddresses.OfferFill(privatePage, target, focus));
        Assert.False(privateAddresses.Capture(privatePage, facts, report));
    }

    [Fact]
    public void ProfileAddressEditsAndDeletionCompareRevisionsAfterReopeningTheVault() {
        using var profile = new LoginVaultProfile();
        var address = new AddressRecord(Guid.NewGuid(), "Fixture", "", "", "", "", ["41 Invented Walk"], "Example City",
            "", "00000", "US", "", "");
        Assert.Equal(LoginVaultStatus.Success, profile.Vault.SaveAddress(address, 0));
        var reopened = profile.Reopen();
        Assert.Equal(LoginVaultStatus.Success, reopened.ReadAddresses(out var list));
        var original = Assert.Single(list);
        Assert.Equal(address.Id, original.Record.Id);
        Assert.Equal(LoginVaultStatus.NoOffer, reopened.SaveAddress(address with { Id = Guid.NewGuid() }, 0, submitted: true));
        Assert.Equal(LoginVaultStatus.Success, reopened.SaveAddress(address with { Label = "Edited fixture" }, original.Revision));
        Assert.Equal(LoginVaultStatus.StaleRevision, profile.Vault.RemoveAddress(address.Id, original.Revision));
        Assert.Equal(LoginVaultStatus.Success, profile.Vault.ReadAddresses(out list));
        Assert.Equal(LoginVaultStatus.Success, profile.Vault.RemoveAddress(address.Id, Assert.Single(list).Revision));
        Assert.Equal(LoginVaultStatus.Success, reopened.ReadAddresses(out list));
        Assert.Empty(list);
    }

    #endregion
}
