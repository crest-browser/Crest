namespace CrestCore.Contracts;

/// The order a person keeps extensions in among Site Controls' tiles on this
/// device, first to last, by extension. A page shows the extensions it names
/// in this order, then any it does not name, by name. The device store keeps
/// it and never syncs it.
public sealed record SiteControlExtensionOrder(IReadOnlyList<string> ExtensionIds) {
    #region Static Variables

    /// The order of a device whose person never moved an extension.
    public static SiteControlExtensionOrder Empty { get; } = new([]);

    #endregion

    #region Actions - Rules

    /// This order with the extensions `shown` in their order, each where one
    /// of them stood among the others, so an extension a page does not show
    /// keeps its place. Those this order did not name yet come after the
    /// rest.
    internal SiteControlExtensionOrder Arranging(IReadOnlyList<string> shown) {
        var arranged = shown.Distinct().ToList();
        var moving = arranged.ToHashSet();
        var next = 0;
        var ids = ExtensionIds.Select(id => moving.Contains(id) ? arranged[next++] : id).ToList();
        ids.AddRange(arranged.Skip(next));
        return new(ids);
    }

    #endregion

    #region Actions - Equality

    public bool Equals(SiteControlExtensionOrder? other) => other is not null && ExtensionIds.SequenceEqual(other.ExtensionIds);

    public override int GetHashCode() => ExtensionIds.Aggregate(0, (hash, id) => HashCode.Combine(hash, id));

    #endregion
}

/// The order of extensions among Site Controls' tiles changed on this device,
/// or a launch published it.
public sealed record SiteControlExtensionOrderChanged(SiteControlExtensionOrder Order) : Change;
