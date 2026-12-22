namespace CrestCore.Application;

/// A filter compiled from the lists in force that answers from any thread. A
/// newer one frees it only once the last reader is done with it.
internal abstract class CompiledFilterOutput(Lock gate, FilterCopies copies, FilterFolder folder, FilterWorkers workers,
    IReadOnlySet<string> conditions) : FilterOutput<ContentFilter>(gate, copies, folder, workers, conditions) {
    #region Variables

    /// How many readers use the filter outside the lock, and the filters
    /// replaced while any did.
    private int readers;
    private readonly List<ContentFilter> retired = [];

    protected override string KeyPrefix => "engine:";

    #endregion

    #region Actions - Reading

    /// What `use` answers from the filter in force, or from null before one is.
    internal TAnswer Read<TAnswer>(Func<ContentFilter?, TAnswer> use) {
        ContentFilter? current;
        lock (Gate) {
            current = InForce;
            readers++;
        }
        try {
            return use(current);
        } finally {
            lock (Gate) {
                if (--readers == 0) {
                    foreach (var filter in retired) filter.Dispose();
                    retired.Clear();
                }
            }
        }
    }

    #endregion

    #region Actions - Putting in force

    protected override void PutInForce(string key, ContentFilter made) {
        Retire();
        base.PutInForce(key, made);
    }

    protected void Retire() {
        if (InForce is not { } filter) return;
        if (readers == 0) filter.Dispose();
        else retired.Add(filter);
    }

    protected override void Discard(ContentFilter made) => made.Dispose();

    #endregion
}

/// The filter Chromium's engines check each request against, and that answers
/// what a document hides on every engine.
internal sealed class EngineFilterOutput(Lock gate, FilterCopies copies, FilterFolder folder, FilterWorkers workers,
    IReadOnlySet<string> conditions) : CompiledFilterOutput(gate, copies, folder, workers, conditions) {
    #region Variables

    /// The slot an engine that checks each request itself checks against,
    /// made when one first asks for it.
    private ContentFilterSlot? slot;

    #endregion

    #region Actions - Slot

    /// The address of the slot, with the filter in force in it. The slot lives
    /// as long as the core.
    internal nint SlotAddress() {
        lock (Gate) {
            if (slot is null) {
                slot = new ContentFilterSlot();
                // The filter compiled before an engine asked goes in at once.
                slot.Install(InForce);
            }
            return slot.Address;
        }
    }

    #endregion

    #region Actions - Making

    protected override IReadOnlyList<FilterInput>? Inputs(FilterPreferences chosen) => Copies.PinnedResources is { } resources
        ? [.. Copies.Subscribed(chosen), resources] : Copies.Subscribed(chosen);

    /// A filter compiled without resources whose text was gone counts too.
    protected override bool IsWanted(string key, FilterPreferences chosen) =>
        base.IsWanted(key, chosen) || key == KeyOf(Copies.Subscribed(chosen));

    protected override (string Key, ContentFilter? Made) Make(string key, IReadOnlyList<FilterInput> inputs, string customFilters) {
        string? resources = null;
        if (inputs.Any(input => input.Name == FilterCopies.ResourcesName)) {
            resources = Folder.Text(FilterCopies.ResourcesName);
            inputs = [.. inputs.Where(input => input.Name != FilterCopies.ResourcesName)];
            // What the folder holds must still be the pinned bytes. Without
            // them the filter is kept under a key that does not name them, so
            // it compiles again once they arrive.
            if (resources is null || !Copies.IsPinned(FilterCopies.Digest(resources))) {
                resources = null;
                key = KeyOf(inputs);
            }
        }
        if (Folder.Engine(key, resources, isProtected: false) is { } saved) return (key, saved);
        // Crest's own baseline and the catalog's lists may run the
        // scriptlets uBlock keeps for trusted lists; the lists the
        // person added and their own filters may not.
        var chosen = new List<string> { BaselineRules };
        var added = new List<string>();
        foreach (var (name, _) in inputs)
            if (RulesOf(name, customFilters) is { } rules) (FilterCopies.IsCatalog(name) ? chosen : added).Add(rules);
        var made = ContentFilter.Compile(chosen, added, resources);
        try {
            Folder.KeepEngine(key, made, isProtected: false);
        } catch {
            made.Dispose();
            throw;
        }
        return (key, made);
    }

    #endregion

    #region Actions - Putting in force

    protected override void PutInForce(string key, ContentFilter made) {
        slot?.Install(made);
        base.PutInForce(key, made);
    }

    #endregion
}

/// The scriptlets that may run in pages the desktop protects: only the
/// catalog's lists as the native host downloaded them, with the pinned
/// resources, since a rule or an address the interface can set may contribute
/// no code there. One that no longer matches the lists leaves at once.
internal sealed class ProtectedScriptletOutput(Lock gate, FilterCopies copies, FilterFolder folder, FilterWorkers workers,
    IReadOnlySet<string> conditions) : CompiledFilterOutput(gate, copies, folder, workers, conditions) {
    #region Variables

    /// Whether the host protects pages at all. Guarded by the lock.
    internal bool IsEnabled { get; set; }

    #endregion

    #region Actions - Making

    protected override IReadOnlyList<FilterInput>? Inputs(FilterPreferences chosen) =>
        IsEnabled && Copies.PinnedResources is { } resources && Copies.NativeCatalog(chosen) is { Count: > 0 } catalog
            ? [.. catalog, resources] : null;

    protected override (string Key, ContentFilter? Made) Make(string key, IReadOnlyList<FilterInput> inputs, string customFilters) {
        if (Verified(inputs[^1]) is not { } resources) return (key, null);
        if (Folder.Engine(key, resources, isProtected: true) is { } saved) return (key, saved);
        List<string> catalog = [.. inputs.SkipLast(1).Select(Verified).OfType<string>().Select(Resolved)];
        if (catalog.Count == 0) return (key, null);
        var made = ContentFilter.Compile(catalog, [], resources);
        try {
            Folder.KeepEngine(key, made, isProtected: true);
        } catch (Exception error) when (FilterFolder.IsDeviceFailure(error)) {
            // The next launch compiles it again.
        }
        return (key, made);
    }

    /// The text of `input`, or null for a file left ahead of its saved state.
    private string? Verified(FilterInput input) =>
        Folder.ExactText(input.Name) is { } text && FilterCopies.Digest(text) == input.Digest ? text : null;

    #endregion

    #region Actions - Putting in force

    protected override void Expire() {
        Retire();
        Clear();
    }

    #endregion
}
