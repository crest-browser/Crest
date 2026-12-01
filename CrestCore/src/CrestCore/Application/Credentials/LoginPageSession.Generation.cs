using System.Security.Cryptography;

using CrestCore.Contracts;

namespace CrestCore.Application;

internal sealed partial class LoginPageSession {
    #region Types

    private sealed record GenerationRequest(LoginPageScope Scope, Guid PageId, string DocumentId, LoginFormTarget Form,
        LoginGenerationFields Target, IReadOnlyDictionary<Guid, StrongPasswordRecipe> Choices, DateTimeOffset OfferedAt);

    #endregion

    #region Actions - Generation

    private LoginVaultStatus OfferGeneration(LoginPageContext context, LoginFormTarget form, LoginPageScope scope,
        LoginGenerationFields target, DateTimeOffset now, out LoginFillOffer? offer) {
        offer = null;
        try {
            var recipe = target.Requirements.Recipe(PasswordStyle.Grouped);
            var primary = Guid.NewGuid();
            var choices = new Dictionary<Guid, StrongPasswordRecipe> { [primary] = recipe };
            var suggestions = new List<LoginSuggestion> { new(primary, "Use Strong Password", "") };
            if (recipe.HasRandomAlternative) {
                var alternative = Guid.NewGuid();
                choices.Add(alternative, target.Requirements.Recipe(PasswordStyle.Random));
                suggestions.Add(new(alternative, "Random with Symbols", ""));
            }
            generation = new(scope, context.PageId, context.Frame.Id, form, target, choices, now);
            offer = new(scope.Origin.Spelling, suggestions.AsReadOnly()) { GeneratesPassword = true };
            return LoginVaultStatus.Success;
        } catch (Rejected) {
            return LoginVaultStatus.NoOffer;
        }
    }

    private LoginVaultStatus Generate(LoginPageContext context, LoginFormTarget form, CredentialFormFacts facts, Guid handle,
        LoginFillSink deliver) {
        var request = generation!;
        generation = null;
        var now = app.Clock.Now;
        if (!context.HasTrustedInput || request.Form != form || now < request.OfferedAt || now - request.OfferedAt > FillLifetime
            || !request.Choices.TryGetValue(handle, out var recipe)
            || !IsCurrentTarget(context, request.Scope, request.PageId, request.DocumentId)
            || new LoginPageForm(facts, request.Scope.Origin, Seconds(now)).GenerationFields() is not { } target
            || target.Requirements != request.Target.Requirements || !target.Fields.SequenceEqual(request.Target.Fields))
            return LoginVaultStatus.StaleRevision;
        Span<byte> password = stackalloc byte[recipe.Length];
        try {
            return StrongPasswordGenerator.Draw(recipe, password)
                ? deliver(context, form, new(null, -1, target.Fields), "", password) : LoginVaultStatus.NoOffer;
        } finally {
            CryptographicOperations.ZeroMemory(password);
        }
    }

    #endregion
}
