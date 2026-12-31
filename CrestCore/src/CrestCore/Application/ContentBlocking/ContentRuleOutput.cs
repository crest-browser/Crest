using System.Text;

using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// The WebKit content rule lists converted from the lists in force, in the
/// folder from one launch to the next. Nothing converts until a WebKit engine
/// asks, so platforms running Chromium alone convert none.
internal sealed class ContentRuleOutput(Lock gate, FilterCopies copies, FilterFolder folder, FilterWorkers workers,
    IReadOnlySet<string> conditions, Action<Change> announce)
    : FilterOutput<ContentRuleListSet>(gate, copies, folder, workers, conditions) {
    #region Static Variables

    /// The most rules one compiled list holds; WebKit refuses more than 150,000.
    private const int RulesPerList = 70_000;

    private const string IdentifierPrefix = "com.pauldavis.crest.content-filter.";

    private static readonly ContentRuleListSet None = new([]);

    #endregion

    #region Variables

    private bool isRequested;

    /// The names stored for the set in force before this one, whose rules the
    /// device keeps for a switch back.
    private IReadOnlySet<string> previous = new HashSet<string>();

    internal ContentRuleListSet Lists {
        get {
            // Wait only for a first local conversion. An update leaves the current rules usable.
            while (true) {
                Task worker;
                lock (Gate) {
                    if (InForce is { } lists) return lists;
                    if (Worker is not { IsCompleted: false } pending) return None;
                    worker = pending;
                }
                worker.ConfigureAwait(ConfigureAwaitOptions.SuppressThrowing).GetAwaiter().GetResult();
            }
        }
    }

    #endregion

    #region Actions - Asking

    /// A cold conversion can publish the baseline before subscriptions arrive.
    /// Pruning then would make WebKit compile the returning set all over again.
    internal IReadOnlyList<string> Unused(IReadOnlyList<string> installed) {
        var chosen = Copies.Chosen;
        lock (Gate) {
            if (InForce is null || Copies.AwaitsDownloads || Key == KeyOf([]) && Copies.ExpectsLists(chosen)) return [];
            return [.. installed.Where(id =>
                (id.StartsWith(IdentifierPrefix, StringComparison.Ordinal) ||
                    id.StartsWith("com.pauldavis.crest.content-blocking.", StringComparison.Ordinal)) &&
                !InForce.Identifiers.Contains(id) && !previous.Contains(id))];
        }
    }

    /// Notes that an engine asked for the rules, and answers whether any are
    /// in force.
    internal bool Request() {
        lock (Gate) {
            isRequested = true;
            return Key is not null;
        }
    }

    #endregion

    #region Actions - Making

    protected override IReadOnlyList<FilterInput>? Inputs(FilterPreferences chosen) => isRequested ? Copies.Subscribed(chosen) : null;

    protected override (string Key, ContentRuleListSet? Made) Make(string key, IReadOnlyList<FilterInput> inputs, string customFilters) {
        // A set of lists runs to tens of megabytes as rules, more than a phone
        // can hold several times over, so the texts and the rules stay in
        // UTF-8, and each compiled list goes straight to its file.
        var texts = new List<byte[]> { Encoding.UTF8.GetBytes(BaselineRules) };
        byte[]? own = null;
        foreach (var (name, _) in inputs) {
            if (RulesOf(name, customFilters) is not { } rulesText) continue;
            var text = Encoding.UTF8.GetBytes(rulesText);
            texts.Add(text);
            if (name == FilterCopies.CustomFiltersName) own = text;
        }
        var rules = ContentFilter.ContentRulesFor(texts);
        // The cosmetic bridge handles subscription hiding. Only personal
        // hiding stays in WebKit, where it applies before first paint.
        rules.Rules.RemoveAll(Hides);
        if (own is not null) rules.Rules.AddRange(ContentFilter.ContentRulesFor([own]).Rules.Where(Hides));

        // Every part needs all exceptions last. Walk the converter's buffer
        // directly instead of copying each chunk into another large array.
        int room = RulesPerList - rules.Exceptions.Count;
        if (room <= 0) throw new InvalidOperationException("The lists hold more exceptions than one compiled list can.");
        List<string> identifiers = [];
        for (int start = 0; start < rules.Rules.Count; start += room) {
            identifiers.Add(Identifier(key, identifiers.Count));
            int offset = start;
            Folder.KeepRuleList(identifiers[^1], file => Write(rules, offset, room, file));
        }
        return (key, new(identifiers));
    }

    private static bool Hides(ReadOnlyMemory<byte> rule) => rule.Span.IndexOf("\"css-display-none\""u8) >= 0;

    private static void Write(ContentFilter.ContentRules rules, int start, int room, Stream file) {
        file.WriteByte((byte)'[');
        int end = Math.Min(start + room, rules.Rules.Count);
        for (int i = start; i < end; i++) {
            if (i > start) file.WriteByte((byte)',');
            file.Write(rules.Rules[i].Span);
        }
        foreach (var exception in rules.Exceptions) {
            file.WriteByte((byte)',');
            file.Write(exception.Span);
        }
        file.WriteByte((byte)']');
    }

    private static string Identifier(string key, int index) => $"{IdentifierPrefix}{key[..16]}.{index}";

    #endregion

    #region Actions - Putting in force

    /// Rules neither this set nor the one before it names are never asked for
    /// again. The one before stays, so switching back, as between Balanced and
    /// Strict, restores it at once.
    protected override void PutInForce(string key, ContentRuleListSet made) {
        if (Key is { } before && before != key && InForce is { } set) previous = NamesStored(before, set);
        base.PutInForce(key, made);
        Folder.KeepOnlyRules(NamesStored(key, made), previous);
    }

    private static HashSet<string> NamesStored(string key, ContentRuleListSet set) => [key, .. set.Identifiers];

    protected override ContentRuleListSet? Restored(string key) =>
        Folder.StoredRuleLists(key, Identifier) is { } identifiers ? new(identifiers) : null;

    protected override void Keep(string key, ContentRuleListSet made) => Folder.KeepRuleListCount(key, made.Identifiers.Count);

    protected override void Announce(ContentRuleListSet made) => announce(new ContentRuleListsChanged(made));

    #endregion
}
