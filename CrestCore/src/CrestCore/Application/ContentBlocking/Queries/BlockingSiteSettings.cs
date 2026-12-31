using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

public sealed record BlockingSiteRow(string Name, SetSiteContentBlocking TurnOn);
public sealed record BlockingSiteList(bool IsSearchable, IReadOnlyList<BlockingSiteRow> Matches);

#endregion

/// One row per origin, even when several Spaces turned blocking off.
[RefreshedBy(typeof(SiteContentBlockingChanged))]
public sealed record BlockingSiteSettings(string Search) : Query<BlockingSiteList> {
    #region Static Variables

    private const int SearchThreshold = 10;

    #endregion

    #region Actions - Answering

    internal override BlockingSiteList Answer(CrestApp app) {
        var sites = app.Device.BlockingSites.DistinctBy(site => site.Origin).ToList();
        bool searchable = sites.Count > SearchThreshold;
        string text = searchable ? Search.Trim() : "";
        List<BlockingSiteRow> matches = [];
        foreach (var site in sites) {
            string name = site.Origin.DisplayName;
            if (name.Contains(text, StringComparison.CurrentCultureIgnoreCase))
                matches.Add(new(name, new(site.SpaceId, site.Origin, Blocks: true)));
        }
        return new(searchable, matches);
    }

    #endregion
}
