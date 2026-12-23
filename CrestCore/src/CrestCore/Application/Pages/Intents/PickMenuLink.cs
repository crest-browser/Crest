using CrestCore.Application;

namespace CrestCore.Contracts;

/// The person picked the row of the engine's own menu that opens the link to
/// `Url`, in the page `PageId` names, in a new tab. The tab its engine then
/// offers for that link goes where a link picked from a menu does, instead of
/// where one the page opens itself does. A page the core no longer hosts opens
/// nothing.
public sealed record PickMenuLink(Guid PageId, string Url) : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) {
        if (pages.Hosted(PageId) is { } page) page.MenuLink = Url;
    }

    #endregion
}
