using System.Text.Json;
using System.Text.Json.Serialization;

using CrestCore.Application;
using CrestCore.Contracts;

namespace CrestCore.Native;

#region Types

internal sealed record HostedLoginChoice(Guid Handle, string Label, string? Detail);
internal sealed record HostedLoginOffer(string Title, string Origin, LoginFieldRect? Field,
    IReadOnlyList<HostedLoginChoice> Choices, string? DismissLabel);

#endregion

/// Owns the observations needed to recheck the current redacted prompt when the
/// native window answers it. Only a report being processed may contain values.
internal sealed class HostedLoginWindow(Guid windowId, LoginPageSession session, LoginManagement management) : IDisposable {
    #region Variables

    private Observation? fill;
    private Observation? save;

    internal LoginManagement Management { get; } = management;
    internal Guid WindowId { get; } = windowId;
    internal HostedLoginOffer? Offer { get; private set; }
    internal ulong OfferRevision { get; private set; }
    internal string HeldFormId => fill?.Target?.FormId ?? "";
    internal string Key { get; private set; } = "";

    #endregion

    #region Actions - Observations

    internal bool Recheck(LoginPageContext context) {
        if (session.IsCurrent(context)) return false;
        Clear();
        Key = "";
        return true;
    }

    internal bool Observe(LoginPageContext context, JsonElement body, ReadOnlyMemory<byte> json) {
        Key = "";
        if (body.ValueKind != JsonValueKind.Object) return false;
        var report = new LoginPageReport(body, json);
        if (!report.IsKnownVersion) return false;
        if (report.EventName == "fieldGeometry" && fill is { } field && field.Matches(context) && field.Target?.FormId == report.FormId
            && Offer is { Field: not null } anchored && report.FieldRect is { } rect) {
            Offer = anchored with { Field = rect };
            return true;
        }
        if (report.EventName == "key" && report.Key == "dismiss" && report.IsTrusted
            && fill is { } old && old.Matches(context) && old.Target?.FormId == report.FormId) {
            session.DismissFill();
            fill = null;
            Offer = null;
            return true;
        }
        if (report.EventName == "key" && report.IsTrusted && fill is { } held && held.Matches(context)
            && held.Target?.FormId == report.FormId && report.Key is "up" or "down" or "choose") {
            if (report.Key == "choose" && !context.HasTrustedInput) return false;
            Key = report.Key;
            return true;
        }
        if (report.Facts(context.Frame) is not { } facts) return false;
        context = context with { HasTrustedInput = report.IsTrusted && context.HasTrustedInput };
        if ((facts.Event == CredentialCaptureEvent.Submit || facts.Event == CredentialCaptureEvent.Username)
            && report.Target is { } submitted) {
            if (report.Capture(session, context, submitted, facts) != LoginVaultStatus.Success) return false;
            ForgetOffers();
            return true;
        }
        if (facts.Event == CredentialCaptureEvent.DocumentState) return OfferSave(context, facts);
        if (facts.Event == CredentialCaptureEvent.Focus && report.Target is { } target) return OfferFill(context, facts, report, target);
        return false;
    }

    private bool OfferFill(LoginPageContext context, CredentialFormFacts facts, LoginPageReport report, LoginFormTarget target) {
        if (save is not null) return false;
        bool hadFill = fill is not null;
        session.DismissFill();
        ForgetOffers();
        if (report.FieldRect is not { } rect || session.OfferFill(context, target, facts, out var accounts) != LoginVaultStatus.Success
            || accounts is null) return hadFill;
        fill = new(context.PageId, context.Frame.Id, facts, target);
        Offer = new($"Passwords in {accounts.SpaceLabel}", accounts.Origin, rect,
            accounts.Suggestions.Select(account => new HostedLoginChoice(account.Handle, account.Label, account.AccountHint)).ToArray(), null);
        OfferRevision++;
        return true;
    }

    private bool OfferSave(LoginPageContext context, CredentialFormFacts facts) {
        if (session.OfferSave(context, facts, out var account) != LoginVaultStatus.Success || account is null) {
            if (save is null || session.HasSaveOffer) return false;
            ForgetOffers();
            return true;
        }
        fill = null;
        save = new(context.PageId, context.Frame.Id, facts, null);
        string action = account.Updates ? "Update" : "Save";
        Offer = new($"{action} password?", account.Origin, null, [new(account.Handle, $"{action} in {account.SpaceLabel}", account.AccountHint)],
            "Not Now");
        OfferRevision++;
        return true;
    }

    #endregion

    #region Actions - Answering

    internal LoginVaultStatus Choose(LoginPageContext context, Guid handle, LoginFillSink sink) {
        if (Offer?.Choices.Any(choice => choice.Handle == handle) != true || !context.HasTrustedInput) return LoginVaultStatus.StaleRevision;
        try {
            if (fill is { Target: { } target } currentFill && currentFill.Matches(context))
                return session.Fill(context, target, currentFill.Facts, handle, sink);
            if (save is { } currentSave && currentSave.Matches(context))
                return session.Save(context, currentSave.Facts, handle);
            session.Clear();
            return LoginVaultStatus.StaleRevision;
        } finally {
            ForgetOffers();
        }
    }

    #endregion

    #region Mutators

    internal void NavigationStarted() {
        session.NavigationStarted();
        ForgetOffers();
    }

    internal void Clear() {
        session.Clear();
        ForgetOffers();
    }

    public void Dispose() {
        session.Dispose();
        ForgetOffers();
    }

    private void ForgetOffers() {
        fill = null;
        save = null;
        Offer = null;
    }

    #endregion

    #region Types

    private sealed record Observation(Guid PageId, string DocumentId, CredentialFormFacts Facts, LoginFormTarget? Target) {
        #region Actions - Scope

        internal bool Matches(LoginPageContext context) => context.PageId == PageId && context.Frame.Id == DocumentId;

        #endregion
    }

    #endregion
}

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase)]
[JsonSerializable(typeof(HostedLoginOffer))]
internal sealed partial class HostedLoginJson : JsonSerializerContext;
