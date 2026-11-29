using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// Ported from `CrestTests/BrowserUtilityListTests.swift` and
/// `CrestTests/BrowserSidebarUtilityCoordinatorTests.swift` to keep the
/// profile-ownership, removal and Space-lock boundaries tested in the core.
public sealed class UtilityListTests {
    #region Static Variables

    private static readonly DateTimeOffset Now = new(2026, 8, 8, 12, 0, 0, TimeSpan.Zero);
    private static readonly DateTimeOffset LocalMidnight = new(2026, 8, 8, 0, 0, 0, TimeSpan.Zero);

    #endregion

    #region Actions - Tests

    [Fact]
    public void DownloadsListDropsRemovedAndForeignProfileRowsAndReflectsLiveUpdates() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows));
        var opened = app.Send(new OpenWorkspace(WorkspaceKind.Practice, null)).OfType<WorkspaceOpened>().Single();
        var space = opened.Session.Spaces[0];
        var foreignProfile = Guid.NewGuid();
        var ownedId = Guid.NewGuid();
        var foreignId = Guid.NewGuid();

        app.Send(new BeginDownload(ownedId, space.ProfileId, "Crest.dmg", Now, IsAcknowledged: false));
        app.Send(new BeginDownload(foreignId, foreignProfile, "Other.dmg", Now, IsAcknowledged: false));
        app.Send(new RecordDownloadTransfer(ownedId, new DownloadTelemetry(400, 1000, 100, 6, IsPaused: false), 0.4));

        var answer = app.Query(new UtilityList(opened.WorkspaceId, space.Id, UtilitySurface.Downloads,
            UtilityFilter.Everything, "", Now, LocalMidnight, UtcOffsetMinutes: 0));

        var row = Assert.Single(Assert.Single(answer.Sections).Rows);
        Assert.Equal(ownedId, row.Id);
        Assert.Equal(space.ProfileId, row.Download!.Download.ProfileId);
        Assert.Equal(0.4, row.Download.Download.Progress);

        app.Send(new CancelDownload(ownedId, "Canceled."));
        app.Send(new RemoveDownload(ownedId));

        var afterRemoval = app.Query(new UtilityList(opened.WorkspaceId, space.Id, UtilitySurface.Downloads,
            UtilityFilter.Everything, "", Now, LocalMidnight, UtcOffsetMinutes: 0));
        Assert.Empty(afterRemoval.Sections);
    }

    [Fact]
    public void LockedAndDeletingSpacesYieldNoUtilityRows() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Desktop));
        var spaceId = Guid.NewGuid();
        var profileId = Guid.NewGuid();
        var otherSpaceId = Guid.NewGuid();
        var archivedTab = new ArchivedTabState(
            new TabState(Guid.NewGuid(), "Archived", "https://archived.crest.test/", null, null, "globe", null, null,
                null, TabPlacement.Current, null, null, Now, null, null, null, false),
            Now,
            ArchiveReason.Closed);
        var historyEntry = new HistoryEntryState(Guid.NewGuid(), "https://history.crest.test/", "History", Now, Now, 1);
        var template = app.Query(new FirstInstallSession()).Spaces[0].Settings;
        var protectedSpace = new SpaceState(
            spaceId,
            profileId,
            template with { Name = "Protected", AccessPolicy = SpaceAccessPolicy.DeviceOwnerAuthentication },
            [],
            [],
            [],
            [archivedTab],
            [historyEntry]);
        var openSpace = new SpaceState(
            otherSpaceId,
            Guid.NewGuid(),
            template with { Name = "Open", AccessPolicy = SpaceAccessPolicy.Open },
            [],
            [],
            [],
            [archivedTab],
            [historyEntry]);
        var seed = new SessionState([protectedSpace, openSpace], otherSpaceId, null, [], AppPreferences.Default);
        var opened = app.Send(new OpenWorkspace(WorkspaceKind.Persistent, seed)).OfType<WorkspaceOpened>().Single();
        app.Send(new BeginDownload(Guid.NewGuid(), profileId, "Secret.dmg", Now, IsAcknowledged: false));

        foreach (var surface in UtilitySurface.All) {
            var lockedAnswer = app.Query(new UtilityList(opened.WorkspaceId, spaceId, surface,
                UtilityFilter.Everything, "", Now, LocalMidnight, UtcOffsetMinutes: 0));
            Assert.Empty(lockedAnswer.Sections);
        }

        var windowId = Guid.NewGuid();
        app.Send(new OpenWindow(windowId, opened.WorkspaceId, Saved: false, CopyingWindowId: null, ShowingSpaceId: otherSpaceId,
            ShowingTabs: [], RestoresTabs: false));
        app.Send(new BeginDeletingSpace(opened.WorkspaceId, windowId, otherSpaceId, Guid.NewGuid()));

        foreach (var surface in UtilitySurface.All) {
            var deletingAnswer = app.Query(new UtilityList(opened.WorkspaceId, otherSpaceId, surface,
                UtilityFilter.Everything, "", Now, LocalMidnight, UtcOffsetMinutes: 0));
            Assert.Empty(deletingAnswer.Sections);
        }
    }

    #endregion
}
