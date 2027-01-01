using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Native;

using Xunit;

namespace CrestCore.Tests;

/// Which rows a utility list holds, by profile ownership, removal and Space
/// lock, and the time sections it sets them in: written by the generated
/// codec, read back as a platform reads them.
public sealed class UtilityListTests {
    #region Static Variables

    private static readonly DateTimeOffset Now = new(2026, 8, 8, 12, 0, 0, TimeSpan.Zero);
    private static readonly DateTimeOffset LocalMidnight = new(2026, 8, 8, 0, 0, 0, TimeSpan.Zero);

    #endregion

    #region Actions - Tests

    [Fact]
    public void PagingPreservesTiesAndReviewsAllMatchesOnlyOnceUntilTheVisitChanges() {
        var visits = Enumerable.Range(0, 1010).Select(i => Visit($"page{i}", Now)).ToArray();
        var (app, workspace, space) = Seeded(DevicePlatform.Windows, [], visits);
        using var lifetime = app;
        var first = Sections(Read(app, workspace, space, UtilitySurface.History));
        Assert.Equal(visits.Length, first.Review!.Count);
        var next = Assert.IsType<UtilityList>(first.Next);
        void CheckPages(UtilityListSections page, bool restoring) {
            var rows = Assert.Single(page.Sections).Rows.ToList();
            while (page.Next is { } query) {
                Assert.Equal(restoring, query.Page!.IsRestoring);
                page = Sections(app.Query(query));
                Assert.Null(page.Review);
                rows.AddRange(Assert.Single(page.Sections).Rows);
            }
            Assert.Equal(visits.Select(v => v.Id), rows.Select(r => r.Id));
        }
        CheckPages(first, restoring: false);
        var same = next with { Page = null };
        var preview = Sections(app.Query(same with { Visit = null }));
        Assert.Equal(first.Sections.Single().Rows.Select(row => row.Id), preview.Sections.Single().Rows.Select(row => row.Id));
        Assert.Null(preview.Next);
        Assert.Equal(first.Next, Sections(app.Query(same)).Next);
        var refresh = Sections(app.Query(same with { Now = Now.AddSeconds(1) }));
        Assert.True(first.FitsPreview);
        Assert.False(refresh.FitsPreview);
        Assert.InRange(refresh.Next!.Page!.Offset, next.Page!.Offset + 1, visits.Length - 1);
        CheckPages(refresh, restoring: true);
        var clear = Confirm(app, first).Clear;
        Assert.Empty(app.Send(clear with { ReviewId = Guid.NewGuid() }));
        var profile = app.Device.Workspace(workspace).Current.KnownSpace(space).ProfileId;
        app.Send(new ClearLibrary(workspace, space, UtilitySurface.History,
            new(profile, [new(visits[0].Id, Now)], [], [])));
        Assert.IsType<UtilityListEmpty>(app.Query(next));
        var updated = Sections(app.Query(next with { Page = null }));
        Assert.Equal(visits.Length - 1, updated.Review!.Count);
        Assert.True(updated.Next!.Page!.IsRestoring);
        Assert.Equal(visits[1].Id, updated.Sections[0].Rows[0].Id);
        next = Assert.IsType<UtilityList>(updated.Next);
        app.Send(new SearchWindowLibrary(next.Visit!.WindowId, next.Visit.ViewId, "page2"));
        Assert.IsType<UtilityListEmpty>(app.Query(next));
    }

    [Fact]
    public void AWindowKeepsEachLibraryViewUntilDismissalAndRetiresOutgoingEditors() {
        using var device = new TestDevice(SessionFixtures.GuardedSession(withOpenSecondSpace: true));
        var space = device.Authority.Current.Spaces[1];
        var first = device.Open(space.Id);
        var second = device.Open(space.Id);

        LibraryDraft Read(Intent intent) => Assert.Single(device.Send(intent).OfType<LibraryDraftChanged>()).Draft;
        ShowWindowLibrary History(Guid window) => new(window, space.Id, space.ProfileId, UtilitySurface.History);

        var history = Read(History(first));
        var other = Read(History(second));
        var search = new SearchWindowLibrary(first, history.Visit.ViewId, "release");
        Read(search);
        var filtered = Read(new EditWindowLibrary(first, history.Visit.ViewId, null,
            new TypeLibraryFilter(LibraryField.Website, "docs.example", false)));
        Assert.Equal("release", filtered.SearchText);
        Assert.Single(filtered.Chips);
        Assert.Empty(device.Send(search with { WindowId = second }));
        Assert.Empty(Read(new SearchWindowLibrary(second, other.Visit.ViewId, "jobs")).Chips);
        Assert.Empty(Read(History(first) with { Surface = UtilitySurface.Downloads }).SearchText);
        var back = Read(History(first));
        Assert.Equal("release", back.SearchText);
        Assert.Equal(filtered.Chips, back.Chips);
        Assert.Empty(device.Send(new EditWindowLibrary(first, history.Visit.ViewId, null, new RemoveLibraryFilters(null))));
        device.Send(new CloseWindowLibrary(first, history.Visit.ViewId));
        Assert.Single(Read(search with { ViewId = back.Visit.ViewId }).Chips);
        device.Send(new CloseWindowLibrary(first, back.Visit.ViewId));
        var reopened = Read(History(first));
        Assert.Empty(reopened.SearchText);
        Assert.Empty(reopened.Chips);
        Assert.Equal("jobs", Read(History(second)).SearchText);
    }

    [Fact]
    public void LeavingOrRelockingASpaceForgetsItsHiddenLibraryDrafts() {
        using var device = new TestDevice(SessionFixtures.GuardedSession(withOpenSecondSpace: true));
        var space = device.Authority.Current.Spaces[0];
        SessionFixtures.Unlock(device.Send, device.Workspace, space.Id);
        var window = device.Open(space.Id);
        var history = new ShowWindowLibrary(window, space.Id, space.ProfileId, UtilitySurface.History);
        LibraryDraft Show(UtilitySurface surface) =>
            Assert.Single(device.Send(history with { Surface = surface }).OfType<LibraryDraftChanged>()).Draft;

        var draft = Show(UtilitySurface.History);
        device.Send(new SearchWindowLibrary(window, draft.Visit.ViewId, "private"));
        var downloads = Show(UtilitySurface.Downloads);
        device.Send(new LockSpace(space.Id));
        Assert.Empty(device.Send(history));
        SessionFixtures.Unlock(device.Send, device.Workspace, space.Id);
        Assert.Empty(device.Send(new SearchWindowLibrary(window, downloads.Visit.ViewId, "late")));
        var cleared = Show(UtilitySurface.History);
        Assert.Empty(cleared.SearchText);
        device.Send(new SearchWindowLibrary(window, cleared.Visit.ViewId, "another"));
        device.Send(new ShowSpace(window, device.Authority.Current.Spaces[1].Id));
        Assert.Empty(device.Send(history));
        device.Send(new ShowSpace(window, space.Id));
        Assert.Empty(Show(UtilitySurface.History).SearchText);
    }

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
        var progress = app.Send(new RecordDownloadTransfer(ownedId, new DownloadTelemetry(400, 1000, 100, 6, IsPaused: false), 0.4));
        var updated = Assert.Single(progress.OfType<DownloadUpdated>());
        Assert.False(updated.RefreshesLibrary);

        var answer = Assert.IsType<UtilityListSections>(app.Query(new UtilityList(opened.WorkspaceId, space.Id,
            UtilitySurface.Downloads, Now, LocalMidnight, LocalMidnight.AddDays(1),
            UtcOffsetMinutes: 0, Visit: null)));

        var row = Assert.IsType<DownloadUtilityRow>(Assert.Single(Assert.Single(answer.Sections).Rows));
        Assert.Equal(ownedId, row.Id);
        Assert.Equal(row.Id, updated.Row.Download.Id);
        Assert.Equal(space.ProfileId, updated.Row.Download.ProfileId);
        Assert.Equal(0.4, updated.Row.Download.Progress);

        var canceled = app.Send(new CancelDownload(ownedId, "Canceled."));
        Assert.True(Assert.Single(canceled.OfType<DownloadUpdated>()).RefreshesLibrary);
        app.Send(new RemoveDownload(ownedId));
        Assert.Equal(0, app.Query(new DownloadBadge(space.ProfileId)).NewCount);

        var afterRemoval = app.Query(new UtilityList(opened.WorkspaceId, space.Id, UtilitySurface.Downloads,
            Now, LocalMidnight, LocalMidnight.AddDays(1), UtcOffsetMinutes: 0, Visit: null));
        Assert.IsType<UtilityListEmpty>(afterRemoval);
    }

    [Fact]
    public void LockedAndDeletingSpacesYieldNoUtilityRows() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Desktop));
        var spaceId = Guid.NewGuid();
        var profileId = Guid.NewGuid();
        var otherSpaceId = Guid.NewGuid();
        var archivedTab = Archived("Archived", "https://archived.crest.test/", Now, ArchiveReason.Closed);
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
                Now, LocalMidnight, LocalMidnight.AddDays(1), UtcOffsetMinutes: 0, Visit: null));
            Assert.IsType<UtilityListEmpty>(lockedAnswer);
            Assert.Empty(app.Query(new LibraryFilterOptions(opened.WorkspaceId, spaceId, surface, LibraryField.Website, "", false, null)));
        }

        var windowId = Guid.NewGuid();
        app.Send(new OpenWindow(windowId, opened.WorkspaceId, Saved: false, CopyingWindowId: null, ShowingSpaceId: otherSpaceId,
            ShowingTabs: [], RestoresTabs: false));
        app.Send(new BeginDeletingSpace(opened.WorkspaceId, windowId, otherSpaceId, Guid.NewGuid()));

        foreach (var surface in UtilitySurface.All) {
            var deletingAnswer = app.Query(new UtilityList(opened.WorkspaceId, otherSpaceId, surface,
                Now, LocalMidnight, LocalMidnight.AddDays(1), UtcOffsetMinutes: 0, Visit: null));
            Assert.IsType<UtilityListEmpty>(deletingAnswer);
            Assert.Empty(app.Query(new LibraryFilterOptions(opened.WorkspaceId, otherSpaceId, surface, LibraryField.Website, "", false, null)));
        }
    }

    /// Rows within the past week stand under their own day, and older rows
    /// under their week, dated by the day it began.
    [Fact]
    public void RecentRowsStandUnderTheirDayAndOlderOnesUnderTheirWeek() {
        var (app, workspace, space) = Seeded(DevicePlatform.Desktop, [], [
            Visit("today", Now),
            Visit("yesterday", Now.AddDays(-1)),
            Visit("three-days", Now.AddDays(-3)),
            Visit("eight-days", Now.AddDays(-8))
        ]);
        using var disposal = app;

        var answer = Sections(Read(app, workspace, space, UtilitySurface.History));

        Assert.Equal([
            (UtilityTimeSection.Today, LocalMidnight),
            (UtilityTimeSection.Yesterday, LocalMidnight.AddDays(-1)),
            (UtilityTimeSection.DaysAgo, LocalMidnight.AddDays(-3)),
            (UtilityTimeSection.LastWeek, LocalMidnight.AddDays(-7))
        ], answer.Sections.Select(section => (section.TimeSection, section.SortDate)));
    }

    /// A month's heading names that month, with its year beside it, in the
    /// person's calendar whether today's offset from UTC is the month's own or
    /// not: here a March visit read in May's daylight time, and an October
    /// visit read in December's standard time.
    [Fact]
    public void AMonthHeadingNamesItsMonthOnEitherSideOfADaylightSavingChange() {
        var chicago = TimeZoneInfo.FindSystemTimeZoneById("America/Chicago");
        (int, int) Named(UtilityText heading) {
            var month = TimeZoneInfo.ConvertTime(Assert.IsType<UtilityDateText>(heading).Date, chicago);
            return (month.Year, month.Month);
        }
        var (app, workspace, space) = Seeded(DevicePlatform.Desktop, [], [
            Visit("march-first", new DateTimeOffset(2026, 3, 1, 0, 30, 0, TimeSpan.FromHours(-6))),
            Visit("october-last", new DateTimeOffset(2026, 10, 31, 22, 0, 0, TimeSpan.FromHours(-5)))
        ]);
        using var disposal = app;

        var inMay = Assert.Single(Sections(Read(app, workspace, space, UtilitySurface.History, "march-first",
            now: new DateTimeOffset(2026, 5, 20, 12, 0, 0, TimeSpan.FromHours(-5)), utcOffsetMinutes: -300)).Sections);
        var inDecember = Assert.Single(Sections(Read(app, workspace, space, UtilitySurface.History, "october-last",
            now: new DateTimeOffset(2026, 12, 15, 12, 0, 0, TimeSpan.FromHours(-6)), utcOffsetMinutes: -360)).Sections);

        Assert.Equal([(2026, 3), (2026, 3)], [Named(inMay.Title), Named(inMay.Caption)]);
        Assert.Equal([(2026, 10), (2026, 10)], [Named(inDecember.Title), Named(inDecember.Caption)]);
    }

    /// The Library lists a Space's archived tabs, its history and its
    /// downloads together, newest first, and combines an archived page and
    /// its visit at the more recent time while keeping both records.
    [Fact]
    public void TheLibraryListsArchiveHistoryAndDownloadsOnceEach() {
        var profileId = Guid.NewGuid();
        var (app, workspace, space) = Seeded(DevicePlatform.Desktop, [
            Archived("Closed Page", "https://closed.example/", Now.AddMinutes(-5), ArchiveReason.Closed)
        ], [
            Visit("closed", Now.AddMinutes(-1)),
            Visit("visited", Now.AddMinutes(-3))
        ], profileId);
        using var disposal = app;
        app.Send(new BeginDownload(Guid.NewGuid(), profileId, "Crest.dmg", Now.AddMinutes(-2), IsAcknowledged: false));

        var rows = Assert.Single(Sections(Read(app, workspace, space, UtilitySurface.Library)).Sections).Rows;

        Assert.Equal([typeof(ArchiveUtilityRow), typeof(DownloadUtilityRow), typeof(HistoryUtilityRow)],
            rows.Select(row => row.GetType()));
    }

    /// Return and the website list identify the same host. The editor adds
    /// alternatives, while the row menu narrows just the website field.
    [Fact]
    public void ChoosingAWebsitePreservesOtherFieldsAndReversesAMatchingExclusion() {
        var (app, workspace, space) = Seeded(DevicePlatform.Desktop, [
            Archived("Closed", "https://closed.example/", Now, ArchiveReason.Closed)
        ], [Visit("closed", Now), Visit("other", Now)]);
        using var disposal = app;
        var surface = UtilitySurface.Library;
        var today = app.Query(new LibraryFilterOptions(workspace, space, surface, LibraryField.Date, "", false, null))
            .Single(option => option.Chip.Choice == UtilityFilter.RecentToday).Chip;
        var filters = new EditedLibraryFilters(surface, [today], null,
            new TypeLibraryFilter(LibraryField.Website, " CLOSED.example ", false)).Result;
        var visit = Present(app, workspace, space, surface, "", filters);
        var search = new LibraryFilterOptions(workspace, space, surface, LibraryField.Website, "closed.example", false, visit);
        var site = Assert.Single(app.Query(search));
        Assert.True(site.Applied);
        Assert.False(site.Typed);
        var other = Assert.Single(app.Query(search with { Text = "other.example" })).Chip;
        filters = new EditedLibraryFilters(surface, filters, null, new PickLibraryFilter(other, FromWebsiteMenu: false)).Result;
        Assert.Equal(2, Confirm(app, Sections(Read(app, workspace, space, surface, chips: filters))).HistoryCount);
        var excluded = site.Chip with { Excluded = true };
        filters = new EditedLibraryFilters(surface, filters, null, new PickLibraryFilter(excluded, FromWebsiteMenu: true)).Result;
        Assert.Equal([today, other, excluded], filters);
        var only = site.Chip;
        var narrowed = new EditedLibraryFilters(surface, filters, null, new PickLibraryFilter(only, FromWebsiteMenu: true)).Result;
        Assert.Equal([today, only], narrowed);
        Assert.Equal(1, Confirm(app, Sections(Read(app, workspace, space, surface, chips: narrowed))).HistoryCount);

        var removed = new EditedLibraryFilters(surface, narrowed, null, new RemoveLibraryFilters(today with { })).Result;
        Assert.Equal([only], removed);
        var late = new EditedLibraryFilters(surface, removed, today, new PickLibraryFilter(other, FromWebsiteMenu: false));
        Assert.Equal(removed, late.Result);
        Assert.Empty(new EditedLibraryFilters(surface, removed, null, new RemoveLibraryFilters(null)).Result);
    }

    /// Search and the rolling date choice narrow the same set, which can
    /// change before the next midnight even when the person does nothing.
    [Fact]
    public void ASearchFilteredToThePastWeekRefreshesWhenTheLastMatchExpires() {
        var expires = Now.AddMinutes(20);
        var (app, workspace, space) = Seeded(DevicePlatform.Desktop, [], [
            Visit("older", expires.AddDays(-7)), Visit("oldest", Now.AddDays(-8)), Visit("newer", Now)
        ]);
        using var disposal = app;
        var history = UtilitySurface.History;
        LibraryChip week = new(LibraryField.Date, UtilityFilter.RecentPastWeek, "", false, null, null);
        var listed = Sections(Read(app, workspace, space, history, " OLD ", chips: [week]));
        Assert.Equal(1, listed.Review!.Count);
        Assert.Equal(expires, listed.RefreshesAt);
        Assert.IsType<UtilityListEmpty>(Read(app, workspace, space, history, "old", now: expires.AddSeconds(1), chips: [week]));
    }

    /// An edited filter can move to another field. A custom range replaces a
    /// preset and keeps both local midnights, even on a short day.
    [Fact]
    public void ChangingAFilterToADateRangeReplacesThePreviousDateAndKeepsTheLastMidnightExclusive() {
        var start = new DateTimeOffset(2026, 3, 8, 0, 0, 0, TimeSpan.FromHours(-6));
        var until = new DateTimeOffset(2026, 3, 9, 0, 0, 0, TimeSpan.FromHours(-5));
        var (app, workspace, space) = Seeded(DevicePlatform.Desktop, [], [Visit("first", start), Visit("next", until)]);
        using var disposal = app;
        var surface = UtilitySurface.History;
        LibraryChip date = new(LibraryField.Date, UtilityFilter.RecentToday, "", false, null, null);
        LibraryChip title = new(LibraryField.Title, null, "next", false, null, null);
        var chips = new EditedLibraryFilters(surface, [date, title], title, new SetLibraryDateRange(start, until)).Result;
        Assert.Single(chips);
        var visit = Assert.Single(Sections(Read(app, workspace, space, surface, chips: chips)).Sections.Single().Rows);
        Assert.Equal(start, visit.Date);
    }

    [Fact]
    public void ClearingTheReviewedViewKeepsUnmatchedRecordsAndRunningDownloads() {
        var profile = Guid.NewGuid();
        var (app, workspace, space) = Seeded(DevicePlatform.Desktop, [
            Archived("A", "https://closed.example/#section", Now.AddDays(-2), ArchiveReason.Closed)
        ], [Visit("closed", Now), Visit("other", Now) with { Title = "closed.example" }, Visit("closed", Now.AddDays(-3))],
            profile);
        using var disposal = app;
        var file = Guid.NewGuid();
        app.Send(new BeginDownload(file, profile, "a.pdf", Now, false));
        app.Send(new AssessDownloadRisk(file, new DownloadRiskAssessment("a.pdf", []), "closed.example"));
        app.Send(new FinishDownload(file, 14));
        app.Send(new BeginDownload(Guid.NewGuid(), profile, "b.pdf", Now, false));
        LibraryChip host = new(LibraryField.Website, null, "closed.example", false, null, null);
        var all = Sections(Read(app, workspace, space, UtilitySurface.Library, chips: [host]));
        Assert.Equal(1, Confirm(app, all).DownloadCount);
        var outdated = new LibrarySelection(profile, [], [], [new(file, Now.AddMinutes(-1))]);
        app.Send(new ClearLibrary(workspace, space, UtilitySurface.Downloads, outdated));
        var second = Guid.NewGuid();
        app.Send(new BeginDownload(second, profile, "second.pdf", Now, false));
        app.Send(new FinishDownload(second, 10));
        var downloads = Sections(Read(app, workspace, space, UtilitySurface.Downloads));
        Assert.Equal(2, downloads.Review!.Count);
        var confirm = Confirm(app, downloads).Clear;
        var incoming = Guid.NewGuid();
        app.Send(new BeginDownload(incoming, profile, "later.pdf", Now, false));
        app.Send(new FinishDownload(incoming, 12));
        var again = new UtilityList(workspace, space, UtilitySurface.Downloads, Now, LocalMidnight, LocalMidnight.AddDays(1), 0, confirm.Visit);
        Assert.Equal(3, Sections(app.Query(again)).Review!.Count);
        var removed = Assert.Single(app.Send(confirm).OfType<DownloadsRemoved>());
        Assert.Equal([profile], removed.ProfileIds);
        Assert.Equal([second, file], removed.DownloadIds);
        Assert.Empty(app.Send(confirm));
        var left = Sections(app.Query(again));
        var remainingFiles = left.Sections.SelectMany(section => section.Rows).Select(row => row.Id);
        Assert.Contains(incoming, remainingFiles);
        Assert.DoesNotContain(file, remainingFiles);
        app.Send(Confirm(app, left).Clear);
        Assert.Single(Sections(Read(app, workspace, space, UtilitySurface.Downloads)).Sections.Single().Rows);
        LibraryChip today = new(LibraryField.Date, UtilityFilter.RecentToday, "", false, null, null);
        var recent = Sections(Read(app, workspace, space, UtilitySurface.Library, chips: [host, today]));
        var review = Confirm(app, recent);
        Assert.Equal(1, review.HistoryCount);
        Assert.Equal(0, review.ArchiveCount);
        var paired = Sections(Read(app, workspace, space, UtilitySurface.Library, chips: [host]));
        var pairedRow = Assert.IsType<ArchiveUtilityRow>(Assert.Single(Assert.Single(paired.Sections).Rows));
        Assert.True(pairedRow.HasHistory);
        Assert.Equal(Now, pairedRow.Date);
        var both = Confirm(app, paired);
        IEnumerable<RemoveLibraryRecord> Removals(LibraryVisit target, Guid id) =>
            app.Query(new LibraryRowMenu(target, id, IsArchive: true)).Rows.OfType<MenuActionRow>()
                .Select(row => row.Choice).OfType<RemoveLibraryRecord>();
        Assert.Equal([0, 2], Removals(both.Clear.Visit, pairedRow.Id).Select(item => item.Selection.History.Count));
        Assert.Equal((3, 2, 1), (both.Count, both.HistoryCount, both.ArchiveCount));
        var clear = review.Clear;
        var visit = clear.Visit;
        var question = new UtilityList(workspace, space, UtilitySurface.Library, Now, LocalMidnight, LocalMidnight.AddDays(1), 0, visit);
        Assert.Null(Sections(app.Query(question with { Visit = null })).Review);
        Assert.IsType<UtilityListEmpty>(app.Query(question with { Visit = visit with { WindowId = both.Clear.Visit.WindowId } }));
        app.Send(new SearchWindowLibrary(visit.WindowId, visit.ViewId, "other"));
        app.Send(new SearchWindowLibrary(visit.WindowId, visit.ViewId, ""));
        Assert.IsType<UtilityListEmpty>(app.Query(question));
        Assert.Empty(app.Send(clear));
        app.Send(new CloseWindowLibrary(visit.WindowId, visit.ViewId));
        app.Send(new ShowWindowLibrary(visit.WindowId, space, profile, UtilitySurface.Library));
        Assert.Empty(app.Send(clear));
        Assert.Equal(2, Confirm(app, Sections(Read(app, workspace, space, UtilitySurface.Library, chips: [host]))).HistoryCount);
        var fresh = Sections(Read(app, workspace, space, UtilitySurface.Library, chips: [host, today]));
        app.Send(Confirm(app, fresh).Clear);
        var earlier = Sections(Read(app, workspace, space, UtilitySurface.Library, chips: [host]));
        var earlierRow = Assert.IsType<ArchiveUtilityRow>(Assert.Single(Assert.Single(earlier.Sections).Rows));
        var earlierClear = Confirm(app, earlier).Clear;
        var visits = Removals(earlierClear.Visit, earlierRow.Id).SelectMany(item => item.Selection.History);
        Assert.Equal(Now.AddDays(-3), Assert.Single(visits).Date);
        app.Send(earlierClear);
        var remaining = Sections(Read(app, workspace, space, UtilitySurface.Library));
        Assert.Equal(0, Confirm(app, remaining).ArchiveCount);
        Assert.Equal("https://other.example/", remaining.Sections.SelectMany(section => section.Rows)
            .OfType<HistoryUtilityRow>().Single().Url);
    }

    /// The badge counts a profile's downloads and those of them still unseen.
    [Fact]
    public void OpeningALibraryPageRequiresTheCurrentVisitAndSelectsItsTab() {
        var closed = Archived("Closed", "https://closed.example/", Now, ArchiveReason.Closed);
        var visit = Visit("history", Now);
        var (app, workspace, space) = Seeded(DevicePlatform.Desktop, [closed], [visit]);
        using var disposal = app;
        var list = Present(app, workspace, space, UtilitySurface.Library, "", []);
        var context = new CommandContext(list.WindowId, PageId: null, InterfaceLayoutDirection.LeftToRight);
        var query = new UtilityList(workspace, space, UtilitySurface.Library, Now, LocalMidnight, LocalMidnight.AddDays(1), 0, list);
        app.Query(query);
        var open = new ChooseMenuEntry(new LibraryPageChoice(list, visit.Id, IsArchive: false), context);
        var selected = Assert.Single(app.Send(open).OfType<PlatformActionRequested>().Select(item => item.Action).OfType<ShowSelectedTab>());
        var current = app.Device.Workspace(workspace);
        Assert.Equal(visit.Url, current.Current.KnownSpace(space).Tabs.Single(tab => tab.Id == selected.TabId).Url);
        var next = app.Send(new SearchWindowLibrary(list.WindowId, list.ViewId, "closed")).OfType<LibraryDraftChanged>().Single().Draft.Visit;
        Assert.Empty(app.Send(open));
        app.Query(query with { Visit = next });
        var restore = new ChooseMenuEntry(new LibraryPageChoice(next, closed.Tab.Id, IsArchive: true), context);
        Assert.Contains(app.Send(restore).OfType<PlatformActionRequested>(), item => item.Action == new ShowSelectedTab(space, closed.Tab.Id));
        Assert.Empty(current.Current.KnownSpace(space).ArchivedTabs);
    }

    [Fact]
    public void TheDownloadsBadgeCountsItsProfilesDownloads() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows));
        var opened = app.Send(new OpenWorkspace(WorkspaceKind.Practice, null)).OfType<WorkspaceOpened>().Single();
        var profileId = opened.Session.Spaces[0].ProfileId;
        app.Send(new BeginDownload(Guid.NewGuid(), profileId, "Seen.pdf", Now, IsAcknowledged: true));
        var finished = Guid.NewGuid();
        app.Send(new BeginDownload(finished, profileId, "Unseen.pdf", Now, IsAcknowledged: false));
        app.Send(new SetDownloadDestination(finished, Path.Combine(Path.GetTempPath(), "Unseen.pdf"), "Unseen.pdf"));
        app.Send(new FinishDownload(finished, 1));
        var other = Guid.NewGuid();
        app.Send(new BeginDownload(Guid.NewGuid(), other, "Foreign.pdf", Now, IsAcknowledged: false));

        var badge = app.Query(new DownloadBadge(profileId));

        Assert.Equal((2, 1), (badge.TotalCount, badge.NewCount));
        Assert.Equal([1, 0], badge.CountsByStackSize);

        var space = opened.Session.Spaces[0].Id;
        var visit = Present(app, opened.WorkspaceId, space, UtilitySurface.Downloads, "", []);
        var history = app.Send(new ShowWindowLibrary(visit.WindowId, space, profileId, UtilitySurface.History))
            .OfType<LibraryDraftChanged>().Single().Draft.Visit;
        Assert.Empty(app.Send(new AcknowledgeDownloads(visit)));
        Assert.Empty(app.Send(new AcknowledgeDownloads(history)));
        var current = app.Send(new ShowWindowLibrary(visit.WindowId, space, profileId, UtilitySurface.Library))
            .OfType<LibraryDraftChanged>().Single().Draft.Visit;
        var single = Guid.NewGuid();
        app.Send(new BeginDownload(single, profileId, "Single.pdf", Now, IsAcknowledged: false));
        Assert.Equal(new DownloadsAcknowledged(profileId), Assert.Single(app.Send(new AcknowledgeDownload(single))));
        Assert.Equal(1, app.Query(new DownloadBadge(profileId)).NewCount);
        app.Send(new BeginDownload(Guid.NewGuid(), profileId, "Another.pdf", Now, IsAcknowledged: false));
        Assert.Equal(new DownloadsAcknowledged(profileId), Assert.Single(app.Send(new AcknowledgeDownloads(current))));
        Assert.Empty(app.Send(new AcknowledgeDownloads(current)));
        Assert.Equal(1, app.Query(new DownloadBadge(other)).NewCount);
        Assert.Equal(0, app.Query(new DownloadBadge(profileId)).NewCount);
    }

    #endregion

    #region Actions - Fixtures

    private static LibraryReview Confirm(CrestApp app, UtilityListSections list) =>
        Assert.IsType<LibraryReview>(app.Query(list.Review!.Request).Review);

    private static (CrestApp App, Guid WorkspaceId, Guid SpaceId) Seeded(DevicePlatform platform,
        IReadOnlyList<ArchivedTabState> archived, IReadOnlyList<HistoryEntryState> history, Guid? profileId = null) {
        var app = new CrestApp(new AppConfiguration(null, platform));
        var spaceId = Guid.NewGuid();
        var template = app.Query(new FirstInstallSession()).Spaces[0].Settings;
        var space = new SpaceState(spaceId, profileId ?? Guid.NewGuid(), template, [], [], [], archived, history);
        var seed = new SessionState([space], spaceId, null, [], AppPreferences.Default);
        var opened = app.Send(new OpenWorkspace(WorkspaceKind.Persistent, seed)).OfType<WorkspaceOpened>().Single();
        return (app, opened.WorkspaceId, spaceId);
    }

    private static ArchivedTabState Archived(string title, string url, DateTimeOffset archivedAt, ArchiveReason reason) => new(
        new TabState(Guid.NewGuid(), title, url, null, null, "globe", null, null, null, TabPlacement.Current, null, null,
            archivedAt, null, null, null, false),
        archivedAt,
        reason);

    private static HistoryEntryState Visit(string name, DateTimeOffset at) =>
        new(Guid.NewGuid(), $"https://{name}.example/", name, at, at, 1);

    private static LibraryVisit Present(CrestApp app, Guid workspace, Guid space, UtilitySurface surface,
        string search, IReadOnlyList<LibraryChip> chips) {
        var window = Guid.NewGuid();
        app.Send(new OpenWindow(window, workspace, false, null, space, [], false));
        LibraryVisit Apply(Intent intent) => Assert.Single(app.Send(intent).OfType<LibraryDraftChanged>()).Draft.Visit;
        var profile = app.Device.Workspace(workspace).Current.KnownSpace(space).ProfileId;
        var visit = Apply(new ShowWindowLibrary(window, space, profile, surface));
        if (search.Length > 0) visit = Apply(new SearchWindowLibrary(window, visit.ViewId, search));
        foreach (var chip in chips) visit = Apply(new EditWindowLibrary(window, visit.ViewId, null, new PickLibraryFilter(chip, false)));
        return visit;
    }

    /// The list's answer for `surface`, written with the generated codec and
    /// read back as a platform receives it. The person's calendar is UTC
    /// unless `now` and `utcOffsetMinutes` say otherwise.
    private static UtilityListAnswer Read(CrestApp app, Guid workspaceId, Guid spaceId, UtilitySurface surface,
        string search = "", DateTimeOffset? now = null, int utcOffsetMinutes = 0,
        IReadOnlyList<LibraryChip>? chips = null) {
        var offset = TimeSpan.FromMinutes(utcOffsetMinutes);
        var localNow = (now ?? Now).ToOffset(offset);
        var localMidnight = new DateTimeOffset(localNow.Year, localNow.Month, localNow.Day, 0, 0, 0, offset);
        var answer = app.Query(new UtilityList(workspaceId, spaceId, surface, localNow, localMidnight, localMidnight.AddDays(1),
            utcOffsetMinutes, Present(app, workspaceId, spaceId, surface, search, chips ?? [])));
        return RoundTrip(answer, ContractCodec.WriteUtilityListAnswer, ContractCodec.ReadUtilityListAnswer);
    }

    private static UtilityListSections Sections(UtilityListAnswer answer) => Assert.IsType<UtilityListSections>(answer);

    private static T RoundTrip<T>(T value, Action<WireWriter, T> write, Func<WireReader, T> read) {
        var reader = new WireReader(AppClient.Encode(writer => write(writer, value)));
        var decoded = read(reader);
        reader.EnsureEnd();
        return decoded;
    }

    #endregion
}
