using System.Text;

namespace CrestCore.Application;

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
        if (Folder.Verified(inputs[^1]) is not { } resources) return (key, null);
        if (Folder.Engine(key, resources, isProtected: true) is { } saved) return (key, saved);
        List<string> catalog = [.. inputs.SkipLast(1).Select(Folder.Verified).OfType<byte[]>().Select(Encoding.UTF8.GetString).Select(Resolved)];
        if (catalog.Count == 0) return (key, null);
        var made = ContentFilter.Compile(catalog, [], resources);
        try {
            Folder.KeepEngine(key, made, isProtected: true);
        } catch (Exception error) when (FilterFolder.IsDeviceFailure(error)) {
            // The next launch compiles it again.
        }
        return (key, made);
    }

    #endregion

    #region Actions - Putting in force

    protected override void Expire() {
        Retire();
        Clear();
    }

    #endregion
}
