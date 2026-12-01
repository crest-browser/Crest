using System.Text;
using System.Text.Unicode;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// The baseline handles visible main-frame sign-in forms. The shared
/// classifier still owns the roles and the capture decision.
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
            || !CredentialFillSource.Saved.Offers(kind) || decision.Form.Purpose != FormPurpose.SignIn
            || decision.Form.CurrentPassword is not { } password) return null;
        int? username = SignInForm.FieldAt(facts.Fields, decision.Form.Username)?.IsVisible == true ? decision.Form.Username : null;
        return new(username, password);
    }

    internal LoginVaultDescriptor? SubmittedAccount(SubmittedLoginValue value, out int passwordField) {
        passwordField = -1;
        if (!Describes(CredentialCaptureEvent.Submit) || !facts.HasFormId || !HasValidFields()) return null;
        var decision = Decide();
        if (decision.Action != CredentialCaptureAction.CaptureCandidate || decision.Form.Purpose != FormPurpose.SignIn
            || decision.UsernameSource != CredentialUsernameSource.Explicit || decision.Form.Username is not { } username
            || decision.Form.KeptPassword is not { } password) return null;
        var account = value(username);
        if (account.Length is 0 or > CredentialRecord.MaximumUsernameLength * 3 || !Utf8.IsValid(account)) return null;
        string usernameValue = Encoding.UTF8.GetString(account).Trim();
        var descriptor = new LoginVaultDescriptor(origin, usernameValue, null, now, now, null, now);
        if (usernameValue.Length == 0 || !descriptor.IsValid) return null;
        passwordField = password;
        return descriptor;
    }

    internal bool ShowsSignIn(CredentialPendingCandidate pending) =>
        Describes(CredentialCaptureEvent.DocumentState)
        && Decide(pending).Action == CredentialCaptureAction.OfferSave;

    private bool Describes(CredentialCaptureEvent kind) =>
        facts.Event == kind && facts.IsMainFrame && facts.FrameOrigin == origin && facts.TopLevelOrigin == origin;

    private bool HasValidFields() =>
        facts.Fields.Count is > 0 and <= MaximumFields && !facts.Fields.Where((field, position) => field.Index != position).Any();

    private CredentialCaptureDecision Decide(CredentialPendingCandidate? pending = null) =>
        facts.Event.Decide(facts, hint: null, pending, now);

    #endregion
}
