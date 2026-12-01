using System.Security.Cryptography;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// The native host's per-window sign-in session. Only redacted offers leave it
/// for presentation. Call Clear on loss of visibility, Space access, extension
/// takeover, inspection or agent input. Navigation dismisses fills and may
/// retain a submission while the same page and origin finish signing in.
internal sealed class LoginPageSession(CrestApp app, LoginVault vault, Guid windowId) : IDisposable {
    #region Static Variables

    private static readonly TimeSpan FillLifetime = TimeSpan.FromSeconds(45);

    #endregion

    #region Variables

    private FillRequest? fill;
    private Submission? submission;
    private RememberedUsername? rememberedUsername;
    private Timer? expiry;
    private bool disposed;

    internal bool HasSaveOffer {
        get {
            lock (app.Gate) return submission?.Offer is not null;
        }
    }

    #endregion

    #region Actions - Fill

    internal LoginVaultStatus OfferFill(LoginPageContext context, LoginFormTarget form, CredentialFormFacts facts,
        out LoginFillOffer? offer, CancellationToken cancellation = default) {
        offer = null;
        lock (app.Gate) {
            fill = null;
            if (!context.HasTrustedInput || !ValidForm(form) || Scope(context, CredentialUse.Fill) is not { } scope)
                return LoginVaultStatus.NoOffer;
            var now = app.Clock.Now;
            if (new LoginPageForm(facts, scope.Origin, Seconds(now)).FillFields() is not { } fields) return LoginVaultStatus.NoOffer;
            var ownerOrder = scope.Owners.Select((owner, index) => (owner, index)).ToDictionary(item => item.owner, item => item.index);
            var accounts = new SortedSet<LoginVaultEntry>(
                Comparer<LoginVaultEntry>.Create((first, second) => CompareAccounts(first, second, ownerOrder)));
            var status = vault.Visit(scope.Owners, entry => {
                if (accounts.Count == CredentialRecord.MaximumRecords && accounts.Max is { } last
                    && ownerOrder[entry.Version.Owner] > ownerOrder[last.Version.Owner]) return false;
                if (entry.Descriptor is { } descriptor && descriptor.Origin.Fills(scope.Origin)) {
                    accounts.Add(entry);
                    if (accounts.Count > CredentialRecord.MaximumRecords && accounts.Max is { } excess) accounts.Remove(excess);
                }
                return true;
            }, cancellation);
            if (status != LoginVaultStatus.Success) return status;
            if (accounts.Count == 0) return LoginVaultStatus.NoOffer;

            var choices = new Dictionary<Guid, LoginVaultRevision>();
            var suggestions = new List<LoginSuggestion>();
            foreach (var account in accounts) {
                // Only authenticated descriptors were entered in the ordered set.
                var descriptor = account.Descriptor!;
                var handle = Guid.NewGuid();
                choices.Add(handle, account.Version);
                suggestions.Add(new(handle, descriptor.DisplayName ?? scope.Origin.Spelling, AccountHint(descriptor.Username)));
            }
            fill = new(scope, context.PageId, context.Frame.Id, form, fields, choices, now);
            offer = new(scope.Origin.Spelling, suggestions.AsReadOnly()) { SpaceLabel = scope.SpaceLabel };
            return LoginVaultStatus.Success;
        }
    }

    private static int CompareAccounts(LoginVaultEntry first, LoginVaultEntry second, IReadOnlyDictionary<Guid, int> ownerOrder) {
        int byOwner = ownerOrder[first.Version.Owner].CompareTo(ownerOrder[second.Version.Owner]);
        if (byOwner != 0) return byOwner;
        int byAccount = StringComparer.CurrentCultureIgnoreCase.Compare(first.Descriptor?.Username, second.Descriptor?.Username);
        return byAccount != 0 ? byAccount : first.Version.Id.CompareTo(second.Version.Id);
    }

    internal LoginVaultStatus Fill(LoginPageContext context, LoginFormTarget form, CredentialFormFacts facts, Guid handle,
        LoginFillSink deliver, CancellationToken cancellation = default) {
        lock (app.Gate) {
            var request = fill;
            fill = null;
            var now = app.Clock.Now;
            if (request is null || !context.HasTrustedInput || request.PageId != context.PageId
                || request.DocumentId != context.Frame.Id || request.Form != form || now < request.OfferedAt
                || now - request.OfferedAt > FillLifetime || !request.Choices.TryGetValue(handle, out var version)
                || Scope(context, CredentialUse.Fill) is not { } scope || !request.Scope.SameAssignment(scope)
                || new LoginPageForm(facts, scope.Origin, Seconds(now)).FillFields() != request.Fields)
                return LoginVaultStatus.StaleRevision;
            var delivered = vault.Read(version, (descriptor, password) => {
                cancellation.ThrowIfCancellationRequested();
                return descriptor.Origin.Fills(scope.Origin)
                    ? deliver(context, form, request.Fields, descriptor.Username, password) : LoginVaultStatus.NoOffer;
            }, cancellation);
            if (delivered == LoginVaultStatus.Success) _ = vault.NoteUse(version, Seconds(now));
            return delivered;
        }
    }

    #endregion

    #region Actions - Saving

    internal LoginVaultStatus Capture(LoginPageContext context, LoginFormTarget form, CredentialFormFacts facts,
        SubmittedLoginValue value, CancellationToken cancellation = default) {
        lock (app.Gate) {
            if (cancellation.IsCancellationRequested) return LoginVaultStatus.Cancelled;
            if (!context.HasTrustedInput || !ValidForm(form) || Scope(context, CredentialUse.OfferSave) is not { } scope)
                return LoginVaultStatus.NoOffer;
            double now = Seconds(app.Clock.Now);
            var hint = UsernameHint(context, scope, now);
            var decision = new LoginPageForm(facts, scope.Origin, now).Submitted(hint?.Hint);
            var formReading = decision.Form;
            if (decision.Action == CredentialCaptureAction.RememberUsername && formReading.Username is { } accountField) {
                rememberedUsername = LoginPageForm.Username(value(accountField)) is { } account
                    ? new(scope, context.PageId, account, new(scope.Origin, scope.Origin, now)) : null;
                return LoginVaultStatus.Success;
            }

            if (decision.ClearsUsernameHint) rememberedUsername = null;
            if (decision.Action != CredentialCaptureAction.CaptureCandidate || formReading.KeptPassword is not { } field)
                return LoginVaultStatus.NoOffer;

            LoginVaultEntry? matchedByPassword = null;
            string? username = null;
            if (decision.UsernameSource == CredentialUsernameSource.Explicit && formReading.Username is { } index)
                username = LoginPageForm.Username(value(index));
            if (decision.UsernameSource == CredentialUsernameSource.Hint)
                username = hint?.Username;
            if (decision.UsernameSource == CredentialUsernameSource.CurrentPassword && formReading.CurrentPassword is { } currentField) {
                var currentPassword = value(currentField).ToArray();
                try {
                    if (!LoginVaultCipher.ValidPassword(currentPassword)) return LoginVaultStatus.BadRecord;
                    var status = Match(scope, null, currentPassword, cancellation, out matchedByPassword);
                    if (status != LoginVaultStatus.Success) return status;
                    username = matchedByPassword?.Descriptor?.Username;
                } finally {
                    CryptographicOperations.ZeroMemory(currentPassword);
                }
            }
            if (username is null) return LoginVaultStatus.NoOffer;
            var descriptor = new LoginVaultDescriptor(scope.Origin, username, null, now, now, null, now);
            var password = value(field);
            if (!LoginVaultCipher.ValidPassword(password)) return LoginVaultStatus.BadRecord;
            var captured = new Submission(scope, context.PageId, descriptor, password.ToArray(), matchedByPassword?.Version);
            foreach (var confirmation in formReading.NewPasswords) {
                if (confirmation == field) continue;
                if (CryptographicOperations.FixedTimeEquals(captured.Password, value(confirmation))) continue;
                CryptographicOperations.ZeroMemory(captured.Password);
                ClearSubmission();
                return LoginVaultStatus.NoOffer;
            }
            ClearSubmission();
            rememberedUsername = null;
            fill = null;
            submission = captured;
            expiry = new Timer(_ => Expire(captured), null, TimeSpan.FromSeconds(CredentialPendingCandidate.Lifetime), Timeout.InfiniteTimeSpan);
            return LoginVaultStatus.Success;
        }
    }

    internal LoginVaultStatus OfferSave(LoginPageContext context, CredentialFormFacts facts, out LoginSaveOffer? offer,
        CancellationToken cancellation = default) {
        offer = null;
        lock (app.Gate) {
            if (submission is not { } current) return LoginVaultStatus.NoOffer;
            if (!CurrentSubmission(context, current)) {
                ClearSubmission();
                return LoginVaultStatus.NoOffer;
            }
            var scope = current.Scope;
            if (!new LoginPageForm(facts, scope.Origin, Seconds(app.Clock.Now)).ShowsSignIn(current.Pending)) {
                current.Offer = null;
                return LoginVaultStatus.NoOffer;
            }
            if (current.Offer is { } shown && shown.DocumentId == context.Frame.Id) return LoginVaultStatus.NoOffer;
            var status = PlanSave(current, cancellation, out var update);
            if (status != LoginVaultStatus.Success) {
                ClearSubmission();
                return status;
            }
            var handle = Guid.NewGuid();
            current.Offer = new(handle, context.Frame.Id, update);
            var owner = update?.Version.Owner ?? scope.Owners[0];
            var spaceLabel = app.Workspace(scope.WorkspaceId).Current.KnownSpace(owner).Settings.Name;
            offer = new(handle, scope.Origin.Spelling, AccountHint(current.Descriptor.Username), owner, spaceLabel, update is not null);
            return LoginVaultStatus.Success;
        }
    }

    internal LoginVaultStatus Save(LoginPageContext context, CredentialFormFacts facts, Guid handle,
        CancellationToken cancellation = default) {
        lock (app.Gate) {
            if (submission is not { Offer: { } offer } current) return LoginVaultStatus.StaleRevision;
            try {
                if (!context.HasTrustedInput || offer.Handle != handle || offer.DocumentId != context.Frame.Id
                    || !CurrentSubmission(context, current)
                    || !new LoginPageForm(facts, current.Scope.Origin, Seconds(app.Clock.Now)).ShowsSignIn(current.Pending))
                    return LoginVaultStatus.StaleRevision;
                if (offer.Update is not { Descriptor: { } saved } existing)
                    return vault.Create(current.Scope.Owners[0], current.Descriptor, current.Password, current.Scope.Owners, cancellation).Status;
                double now = Seconds(app.Clock.Now);
                var updated = saved with { UpdatedAt = now, PasswordChangedAt = now };
                return vault.Update(existing.Version, updated, current.Password, cancellation).Status;
            } finally {
                ClearSubmission();
            }
        }
    }

    private LoginVaultStatus PlanSave(Submission current, CancellationToken cancellation, out LoginVaultEntry? update) {
        update = null;
        var match = current.MatchedByPassword;
        if (match is null) {
            var status = Match(current.Scope, current.Descriptor, null, cancellation, out var account);
            if (status != LoginVaultStatus.Success) return status;
            match = account?.Version;
        }
        if (match is not { } version) return LoginVaultStatus.Success;

        CredentialStoredComparison? comparison = null;
        LoginVaultEntry? existing = null;
        var read = vault.Read(version, (descriptor, password) => {
            comparison = new(version.Id, CryptographicOperations.FixedTimeEquals(current.Password, password));
            existing = new(version, descriptor);
            return LoginVaultStatus.Success;
        }, cancellation);
        if (read != LoginVaultStatus.Success) return read;
        if (!CredentialSavePlan.For(version.Id, comparison).RequiresConfirmation) return LoginVaultStatus.NoOffer;
        update = existing;
        return LoginVaultStatus.Success;
    }

    private LoginVaultStatus Match(LoginPageScope scope, LoginVaultDescriptor? candidate, byte[]? password,
        CancellationToken cancellation, out LoginVaultEntry? match) {
        LoginVaultEntry? best = null;
        void Consider(LoginVaultEntry entry) {
            var account = entry.Descriptor!.Account(entry.Version.Id);
            if (best is { Descriptor: { } prior } && !prior.Account(best.Version.Id).IsLessRecentThan(account)) return;
            best = entry;
        }

        var status = candidate is not null
            ? vault.Visit(scope.Owners, entry => {
                if (LoginVault.Matches(entry, candidate)) Consider(entry);
                return true;
            }, cancellation)
            : vault.VisitLogins(scope.Owners, (version, descriptor, stored) => {
                if (descriptor?.Origin.Fills(scope.Origin) == true && CryptographicOperations.FixedTimeEquals(stored, password))
                    Consider(new(version, descriptor));
            }, cancellation);
        match = best;
        return status;
    }

    private RememberedUsername? UsernameHint(LoginPageContext context, LoginPageScope scope, double now) {
        if (rememberedUsername is { } remembered && remembered.PageId == context.PageId
            && remembered.Scope.SameAssignment(scope) && remembered.Hint.Applies(scope.Origin, scope.Origin, now))
            return remembered;
        rememberedUsername = null;
        return null;
    }

    private bool CurrentSubmission(LoginPageContext context, Submission current) =>
        context.PageId == current.PageId && Scope(context, CredentialUse.OfferSave) is { } scope && current.Scope.SameAssignment(scope)
        && current.Pending.SaveValidity(scope.Origin, Seconds(app.Clock.Now)) == CredentialSaveValidity.Accepted;

    #endregion

    #region Actions - Scope

    private LoginPageScope? Scope(LoginPageContext context, CredentialUse use) =>
        !disposed && context.WindowId == windowId ? LoginPageScope.Current(app, context, use) : null;

    /// Checks whether a host may keep its current prompt or captured submission.
    internal bool IsCurrent(LoginPageContext context) {
        lock (app.Gate) {
            if (rememberedUsername is not null && (Scope(context, CredentialUse.Fill) is not { } hintScope
                    || UsernameHint(context, hintScope, Seconds(app.Clock.Now)) is null))
                rememberedUsername = null;
            if (submission is { } candidate) return CurrentSubmission(context, candidate);
            if (fill is not { } request) return !disposed;
            return context.PageId == request.PageId && context.Frame.Id == request.DocumentId
                && Scope(context, CredentialUse.Fill) is { } scope && request.Scope.SameAssignment(scope);
        }
    }

    private static bool ValidForm(LoginFormTarget target) =>
        !string.IsNullOrWhiteSpace(target.FormId) && target.ReadingId > 0;

    private static double Seconds(DateTimeOffset instant) => instant.ToUnixTimeMilliseconds() / 1000d;

    private static string AccountHint(string username) => username.Length > 2 && char.IsAsciiLetterOrDigit(username[0])
        ? $"{username[0]}••••" : "••••";

    #endregion

    #region Mutators

    internal void NavigationStarted() {
        lock (app.Gate) {
            fill = null;
            if (submission is not null) submission.Offer = null;
        }
    }

    internal void DismissFill() {
        lock (app.Gate) fill = null;
    }

    internal void Clear() {
        lock (app.Gate) {
            fill = null;
            rememberedUsername = null;
            ClearSubmission();
        }
    }

    public void Dispose() {
        lock (app.Gate) {
            disposed = true;
            fill = null;
            rememberedUsername = null;
            ClearSubmission();
        }
    }

    private void Expire(Submission captured) {
        lock (app.Gate) {
            if (ReferenceEquals(captured, submission)) ClearSubmission();
        }
    }

    private void ClearSubmission() {
        if (submission is not null) CryptographicOperations.ZeroMemory(submission.Password);
        submission = null;
        expiry?.Dispose();
        expiry = null;
    }

    #endregion

    #region Types

    private sealed record FillRequest(LoginPageScope Scope, Guid PageId, string DocumentId, LoginFormTarget Form, LoginFillFields Fields,
        IReadOnlyDictionary<Guid, LoginVaultRevision> Choices, DateTimeOffset OfferedAt);

    private sealed record RememberedUsername(LoginPageScope Scope, Guid PageId, string Username, CredentialUsernameHint Hint);
    private sealed record SaveRequest(Guid Handle, string DocumentId, LoginVaultEntry? Update);

    private sealed class Submission(LoginPageScope scope, Guid pageId, LoginVaultDescriptor descriptor, byte[] password,
        LoginVaultRevision? matchedByPassword) {
        #region Variables

        internal LoginPageScope Scope { get; } = scope;
        internal Guid PageId { get; } = pageId;
        internal LoginVaultDescriptor Descriptor { get; } = descriptor;
        internal byte[] Password { get; } = password;
        internal CredentialPendingCandidate Pending { get; } = new(scope.Origin, descriptor.CreatedAt);
        internal LoginVaultRevision? MatchedByPassword { get; } = matchedByPassword;
        internal SaveRequest? Offer { get; set; }

        #endregion
    }

    #endregion
}
