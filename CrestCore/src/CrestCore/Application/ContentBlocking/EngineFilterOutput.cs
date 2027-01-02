namespace CrestCore.Application;

/// The filter Chromium's engines check each request against, and that answers
/// what a document hides on every engine. Requests wait for the first filter
/// for at most `longestWait`, so a slow device or a build that hangs never
/// keeps pages from loading.
internal sealed class EngineFilterOutput(Lock gate, FilterCopies copies, FilterFolder folder, FilterWorkers workers,
    IReadOnlySet<string> conditions, TimeSpan longestWait) : CompiledFilterOutput(gate, copies, folder, workers, conditions) {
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
                slot = new ContentFilterSlot(waitsForFirstInstall: true);
                if (InForce is not null) slot.Install(InForce);
                else Workers.Add(ReleaseWithoutFilter(slot));
            }
            return slot.Address;
        }
    }

    /// A successful build installs under the lock. On failure or shutdown, or
    /// once requests waited long enough, release them with the ordinary
    /// empty-slot behavior. A late filter still goes in once it is made.
    private async Task ReleaseWithoutFilter(ContentFilterSlot waiting) {
        await Task.WhenAny(FirstAsync(), Task.Delay(longestWait)).ConfigureAwait(false);
        lock (Gate)
            if (InForce is null) waiting.Install(null);
    }

    #endregion

    #region Actions - Making

    protected override IReadOnlyList<FilterInput>? Inputs(FilterPreferences chosen) => Copies.PinnedResources is { } resources
        ? [.. Copies.Subscribed(chosen), resources] : Copies.Subscribed(chosen);

    /// A filter compiled without resources whose text was gone counts too.
    protected override bool IsWanted(string key, FilterPreferences chosen) =>
        base.IsWanted(key, chosen) || key == KeyOf(Copies.Subscribed(chosen));

    protected override (string Key, ContentFilter? Made) Make(string key, IReadOnlyList<FilterInput> inputs, string customFilters) {
        byte[]? resources = null;
        if (inputs.Count > 0 && inputs[^1].Name == FilterCopies.ResourcesName) {
            try {
                resources = Folder.Verified(inputs[^1]);
            } catch (Exception error) when (error is IOException or UnauthorizedAccessException) {
                // The filter can still block without its resources.
            }
            inputs = [.. inputs.SkipLast(1)];
            // Without the pinned bytes the filter gets a key that does not
            // name them, so it compiles again once they arrive.
            if (resources is null) key = KeyOf(inputs);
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
