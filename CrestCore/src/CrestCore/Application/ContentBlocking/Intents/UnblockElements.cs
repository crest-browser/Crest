using CrestCore.Application;

namespace CrestCore.Contracts;

/// Shows again what the person blocked on the site `PageUrl` shows: the core
/// removes the rules of their own filters that hide elements on its host.
public sealed record UnblockElements(string PageUrl) : FilterSubscriptionIntent {
    #region Actions - Content blocking

    internal override bool Apply(Device device) =>
        ElementRule.HostOf(PageUrl) is { } host && device.RemoveCustomFilters(line => ElementRule.Hides(line, host));

    #endregion
}
