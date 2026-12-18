using CrestCore.Application;

namespace CrestCore.Contracts;

/// Asks the tab share running on one page to capture a different tab. The
/// request reaches the engine, and publishes the capturer: its offer withdraws
/// until the engine reports, which is how the sidebars that drew the row learn
/// one request at a time is in flight. The capture keeps its current source
/// until that report.
/// `Revision` is the capture the person saw, which a view that missed a report
/// gets wrong, and `WindowId` is the window the person acted in. Refused when
/// the capture is not one this device hosts at the origin Meet validates, when
/// its view is out of date or a change already waits for the engine, when the
/// Space is locked, when the window is not open over the capturer's workspace,
/// or when the destination is not another live page of the capturer's Space
/// that a tab holds.
public sealed record SwitchSharedTab(Guid CapturingPageId, Guid SessionId, long Revision, Guid DestinationPageId, Guid WindowId)
    : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) =>
        pages.RequestTabShareSwitch(CapturingPageId, SessionId, Revision, DestinationPageId, WindowId, turn);

    #endregion
}
