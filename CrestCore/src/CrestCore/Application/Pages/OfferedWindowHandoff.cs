using CrestCore.Contracts;

namespace CrestCore.Application;

/// An adopted popup belongs to its opener until the shell assigns its native
/// frame. The notice survives a reload of either interface.
internal sealed class OfferedWindowHandoff(OfferedWindowAdopted notice) {
    #region Variables

    internal OfferedWindowAdopted Notice { get; private set; } = notice;

    #endregion

    #region Actions - Presentation

    internal void Assign(Guid shellWindowId, ChangeFeed changes) {
        if (Notice.ShellWindowId is not null) return;
        Notice = Notice with { ShellWindowId = shellWindowId };
        changes.Publish(Notice);
    }

    /// An unassigned popup needs the opener in the same window. Once
    /// assigned, the native frame can outlive the opener.
    internal bool IsStranded(Pages pages) => Notice.ShellWindowId is null
        && (pages.Hosted(Notice.SourcePageId) is not { } source
            || !source.Phase.HoldsEnginePage
            || source.WindowId != Notice.WindowId
            || (source.TabId is not null && (Notice.SourceIsQuickWindow || pages.Tab(source) is null))
            || pages.Device.Snapshot(Notice.WorkspaceId, Notice.WindowId) is null);

    #endregion
}
