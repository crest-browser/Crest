using System.Globalization;
using System.Text;

namespace CrestCore.Contracts;

#region Types

/// Who an agent is, as macOS verified the program that runs it: a signed
/// program by its team and signing identifier, any other by its path.
/// `Client` is the name the agent gave, which counts only for a general
/// interpreter such as node or python, since every agent it runs shares its
/// signature.
public sealed record AgentIdentity(string? TeamId, string? SigningId, string? Path, string? Client) {
    #region Static Variables

    public const int MaximumField = 255;
    public const int MaximumPath = 1024;

    #endregion

    #region Actions - Rules

    /// The identity with the name its agent gave cleaned as Crest shows names,
    /// which is how the device keeps and compares it.
    internal AgentIdentity Normalized() => this with { Client = AgentPreferences.CleanName(Client) };

    /// Whether the identity names a program: a team and signing identifier,
    /// or an absolute path, each within its bounds.
    internal bool IsValid {
        get {
            bool signed = !string.IsNullOrWhiteSpace(TeamId) && !string.IsNullOrWhiteSpace(SigningId) && Path is null
                && TeamId.Length <= MaximumField && SigningId.Length <= MaximumField;
            bool located = TeamId is null && SigningId is null && Path is { Length: > 1 and <= MaximumPath } path
                && path.StartsWith('/');
            return (signed || located) && Client is null or { Length: > 0 and <= AgentPreferences.MaximumName };
        }
    }

    #endregion
}

/// An agent the person allowed, and the name Crest shows it by.
public sealed record ApprovedAgent(AgentIdentity Identity, string Name);

#endregion

/// Whether agents, such as coding agents and scripts the person runs, may use
/// Crest on this Mac; the Spaces of the person's own session they may reach,
/// and in which of those they may run scripts in a page's own world or, never
/// both in one Space, ask Crest to fill a saved password, which they never
/// read; and the agents the person allowed. What agents may do in a Space
/// holds for its whole group, which browses with one session. The device
/// store keeps them and never syncs them. Each edit answers the revised
/// preferences, or throws the rule that refuses it.
public sealed record AgentPreferences(bool IsOn, IReadOnlyList<Guid> SpaceIds, IReadOnlyList<Guid> ScriptSpaceIds,
    IReadOnlyList<Guid> SignInSpaceIds, IReadOnlyList<ApprovedAgent> Agents) {
    #region Static Variables

    /// The preferences of a device that never chose any: off, reaching no
    /// Space and trusting no agent.
    internal static AgentPreferences Off { get; } = new(IsOn: false, [], [], [], []);

    public const int MaximumAgents = 32;
    public const int MaximumName = 64;

    #endregion

    #region Actions - Spaces

    /// Allows or stops allowing agents to reach `spaceId`. An allowed Space
    /// keeps its place, and a newly allowed one goes after the others; agents
    /// neither run scripts nor sign in in a Space they no longer reach.
    public AgentPreferences Allowing(Guid spaceId, bool allowed) =>
        (this with { SpaceIds = Choosing(SpaceIds, spaceId, allowed) }).Normalized();

    /// A deleted Space is no longer one agents may reach.
    public AgentPreferences Forgetting(Guid spaceId) => Allowing(spaceId, allowed: false);

    /// `spaceId` takes the choices of the Space `primaryId`, whose group it
    /// joined, started or left: agents reach it, run scripts in its pages and
    /// sign in there exactly when they do in the primary's.
    public AgentPreferences Sharing(Guid spaceId, Guid primaryId) => (this with {
        SpaceIds = Choosing(SpaceIds, spaceId, SpaceIds.Contains(primaryId)),
        ScriptSpaceIds = Choosing(ScriptSpaceIds, spaceId, RunsScripts(primaryId)),
        SignInSpaceIds = Choosing(SignInSpaceIds, spaceId, SignsAgentsIn(primaryId))
    }).Normalized();

    /// `spaces` with `spaceId` in it when `chosen`, where a Space it holds
    /// keeps its place and a new one goes after the others, and without it
    /// otherwise.
    private static IReadOnlyList<Guid> Choosing(IReadOnlyList<Guid> spaces, Guid spaceId, bool chosen) {
        if (!chosen) return [.. spaces.Where(candidate => candidate != spaceId)];
        return spaces.Contains(spaceId) ? spaces : [.. spaces, spaceId];
    }

    #endregion

    #region Actions - Scripts and sign-in

    /// Whether agents may run scripts in the pages of `spaceId`. A Space of a
    /// group takes the choice of its primary, which agents reach it through.
    public bool RunsScripts(Guid spaceId) => ScriptSpaceIds.Contains(spaceId);

    /// Whether agents may ask Crest to fill saved passwords in the pages of
    /// `spaceId`. A Space of a group takes the choice of its primary.
    public bool SignsAgentsIn(Guid spaceId) => SignInSpaceIds.Contains(spaceId);

    /// Lets agents run scripts in the pages of `group`, the Spaces that browse
    /// with `spaceId`'s session, or stops them. Refused with
    /// `AgentSpaceUnavailable` for a Space agents don't reach, and with
    /// `AgentScriptsOrSignIn` while they may sign in with saved passwords in
    /// the group, which a page's own scripts could read once filled.
    public AgentPreferences RunningScripts(Guid spaceId, IReadOnlyList<Guid> group, bool runs) =>
        (this with { ScriptSpaceIds = ChoosingGroup(ScriptSpaceIds, spaceId, group, runs, SignInSpaceIds) }).Normalized();

    /// Lets agents ask Crest to fill saved passwords in the pages of `group`,
    /// the Spaces that browse with `spaceId`'s session, or stops them. Refused
    /// with `AgentSpaceUnavailable` for a Space agents don't reach, and with
    /// `AgentScriptsOrSignIn` while they may run scripts in the group's pages.
    public AgentPreferences SigningIn(Guid spaceId, IReadOnlyList<Guid> group, bool signs) =>
        (this with { SignInSpaceIds = ChoosingGroup(SignInSpaceIds, spaceId, group, signs, ScriptSpaceIds) }).Normalized();

    /// `spaces`, what agents may do in some Spaces, with every Space of
    /// `group` in it when `chosen` and none of them otherwise. Choosing it is
    /// refused while agents don't reach `spaceId`, and while `other`, what
    /// they may never do beside it, holds a Space of the group.
    private IReadOnlyList<Guid> ChoosingGroup(IReadOnlyList<Guid> spaces, Guid spaceId, IReadOnlyList<Guid> group, bool chosen,
        IReadOnlyList<Guid> other) {
        ArgumentNullException.ThrowIfNull(group);
        if (chosen && !SpaceIds.Contains(spaceId)) throw new Rejected(new AgentSpaceUnavailable(spaceId));
        if (chosen && group.Any(other.Contains)) throw new Rejected(new AgentScriptsOrSignIn());
        return group.Aggregate(spaces, (chosenSpaces, space) => Choosing(chosenSpaces, space, chosen));
    }

    /// The preferences a device store holds, where `scriptsEverywhere` is the
    /// choice an older build kept for every page, which covers each Space
    /// agents reach now.
    internal AgentPreferences Restored(bool scriptsEverywhere) =>
        (scriptsEverywhere ? this with { ScriptSpaceIds = SpaceIds } : this).Normalized();

    /// The preferences as the device keeps them, which every edit and every
    /// restore answers: agents run scripts and sign in only in Spaces they
    /// reach, each once, and never both in one Space. A Space kept with both,
    /// as an older build could leave it, keeps scripts. A group's Spaces take
    /// the choice of its primary, which edits keep for the whole group.
    private AgentPreferences Normalized() {
        IReadOnlyList<Guid> scripts = [.. ScriptSpaceIds.Where(SpaceIds.Contains).Distinct()];
        IReadOnlyList<Guid> signIns =
            [.. SignInSpaceIds.Where(space => SpaceIds.Contains(space) && !scripts.Contains(space)).Distinct()];
        return this with { ScriptSpaceIds = scripts, SignInSpaceIds = signIns };
    }

    #endregion

    #region Actions - Agents

    /// Whether the person allowed the agent `identity` names.
    public bool Approves(AgentIdentity identity) {
        ArgumentNullException.ThrowIfNull(identity);
        var normalized = identity.Normalized();
        return Agents.Any(agent => agent.Identity == normalized);
    }

    /// Trusts `agent` from now on, under its cleaned name. An agent approved
    /// before keeps its place and takes the new name. Refused with
    /// `InvalidAgent` for an identity that names no program or a name with
    /// nothing to show, and with `AgentsFull` past `MaximumAgents`.
    public AgentPreferences Approving(ApprovedAgent agent) {
        ArgumentNullException.ThrowIfNull(agent);
        var identity = agent.Identity.Normalized();
        if (!identity.IsValid || CleanName(agent.Name) is not { } name) throw new Rejected(new InvalidAgent(MaximumName));
        var approved = new ApprovedAgent(identity, name);
        if (Agents.Any(candidate => candidate.Identity == identity))
            return this with { Agents = [.. Agents.Select(candidate => candidate.Identity == identity ? approved : candidate)] };
        if (Agents.Count >= MaximumAgents) throw new Rejected(new AgentsFull(MaximumAgents));
        return this with { Agents = [.. Agents, approved] };
    }

    /// Stops trusting the agent `identity` names; the next time it asks, the
    /// person is asked again.
    public AgentPreferences Forgetting(AgentIdentity identity) {
        ArgumentNullException.ThrowIfNull(identity);
        var normalized = identity.Normalized();
        return this with { Agents = [.. Agents.Where(candidate => candidate.Identity != normalized)] };
    }

    #endregion

    #region Actions - Names

    /// `name` as Crest shows it: without control or formatting characters,
    /// such as the ones that reverse text, with runs of space as one, and at
    /// most `MaximumName` characters, never cut inside a character or left
    /// ending in a space; null when nothing is left to show. Cleaning a
    /// cleaned name leaves it as it is, so a stored name finds itself again.
    public static string? CleanName(string? name) {
        if (name is null) return null;
        var cleaned = new StringBuilder();
        bool spaced = false;
        foreach (var rune in name.EnumerateRunes()) {
            var category = Rune.GetUnicodeCategory(rune);
            if (category is UnicodeCategory.Control or UnicodeCategory.Format or UnicodeCategory.LineSeparator
                or UnicodeCategory.ParagraphSeparator or UnicodeCategory.Surrogate or UnicodeCategory.PrivateUse
                or UnicodeCategory.OtherNotAssigned || Rune.IsWhiteSpace(rune)) {
                spaced = cleaned.Length > 0;
                continue;
            }
            // A space is kept only with the character after it, and neither
            // is kept past the limit.
            int length = (spaced ? 1 : 0) + rune.Utf16SequenceLength;
            if (cleaned.Length + length > MaximumName) break;
            if (spaced) cleaned.Append(' ');
            spaced = false;
            cleaned.Append(rune.ToString());
        }
        return cleaned.Length == 0 ? null : cleaned.ToString();
    }

    #endregion

    #region Actions - Equality

    public bool Equals(AgentPreferences? other) => other is not null && IsOn == other.IsOn && SpaceIds.SequenceEqual(other.SpaceIds)
        && ScriptSpaceIds.SequenceEqual(other.ScriptSpaceIds) && SignInSpaceIds.SequenceEqual(other.SignInSpaceIds)
        && Agents.SequenceEqual(other.Agents);

    public override int GetHashCode() =>
        HashCode.Combine(IsOn, SpaceIds.Count, ScriptSpaceIds.Count, SignInSpaceIds.Count, Agents.Count);

    #endregion
}
