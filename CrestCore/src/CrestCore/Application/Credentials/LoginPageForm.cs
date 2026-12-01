using System.Text;
using System.Text.Unicode;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// Reads one visible main-frame form using the shared credential classifier.
internal sealed class LoginPageForm(CredentialFormFacts facts, CredentialOrigin origin, double now) {
    #region Static Variables

    private const int MaximumFields = 40;

    #endregion

    #region Actions - Reading

    internal LoginFillFields? FillFields() {
        if (!Describes(CredentialCaptureEvent.Focus) || !facts.HasFormId || !facts.HasFillTarget || !HasValidFields()
            || SignInForm.FieldAt(facts.Fields, facts.FocusedField)?.IsVisible != true) return null;
        var decision = Decide();
        if (decision.Action != CredentialCaptureAction.OfferFill || decision.PasswordKind is not { } kind
            || !CredentialFillSource.Saved.Offers(kind)
            || decision.Form.CurrentPassword is not { } password) return null;
        int? username = SignInForm.FieldAt(facts.Fields, decision.Form.Username)?.IsVisible == true ? decision.Form.Username : null;
        return new(username, password);
    }

    internal CredentialCaptureDecision Submitted(CredentialUsernameHint? hint) =>
        HasValidFields() && facts.HasFormId
        && (Describes(CredentialCaptureEvent.Submit) || Describes(CredentialCaptureEvent.Username))
            ? Decide(hint: hint) : CredentialCaptureDecision.For(CredentialCaptureAction.Ignore);

    internal static string? Username(ReadOnlySpan<byte> value) {
        if (value.Length is 0 or > CredentialRecord.MaximumUsernameLength * 3 || !Utf8.IsValid(value)) return null;
        string username = Encoding.UTF8.GetString(value).Trim();
        return username.Length is > 0 and <= CredentialRecord.MaximumUsernameLength ? username : null;
    }

    internal bool ShowsSignIn(CredentialPendingCandidate pending) =>
        Describes(CredentialCaptureEvent.DocumentState)
        && Decide(pending).Action == CredentialCaptureAction.OfferSave;

    private bool Describes(CredentialCaptureEvent kind) =>
        facts.Event == kind && facts.IsMainFrame && facts.FrameOrigin == origin && facts.TopLevelOrigin == origin;

    private bool HasValidFields() =>
        facts.Fields.Count is > 0 and <= MaximumFields && !facts.Fields.Where((field, position) => field.Index != position).Any();

    private CredentialCaptureDecision Decide(CredentialPendingCandidate? pending = null, CredentialUsernameHint? hint = null) =>
        facts.Event.Decide(facts, hint, pending, now);

    #endregion
}
