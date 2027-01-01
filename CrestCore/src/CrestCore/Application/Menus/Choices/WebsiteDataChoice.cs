using CrestCore.Application;

namespace CrestCore.Contracts;

/// Removes every category that clears by site for the selected site and profile.
public sealed record WebsiteDataChoice(Guid ProfileId, bool Ephemeral, string Site) : MenuChoice {
    #region Actions - Choosing

    internal override void Perform(CommandTurn turn) {
        if (string.IsNullOrWhiteSpace(Site)) return;
        turn.Commit(new DeleteSiteData(turn.App.Ids.Next(), ProfileId, Ephemeral, [Site],
            [.. BrowsingDataCategory.All.Where(category => category.ClearsBySite)]));
    }

    #endregion
}
