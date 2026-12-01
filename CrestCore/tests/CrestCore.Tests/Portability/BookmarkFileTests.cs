using System.Text;

using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

public sealed partial class BrowserContractsTests {
    [Fact]
    public void AnHtmlBookmarkFileKeepsNestedFoldersAndOnlyWebLinks() {
        using var folder = new BrowserDataFolder();
        var path = folder.Write("Nested # bookmarks.htm", """
            <!DOCTYPE NETSCAPE-Bookmark-file-1>
            <DL><p>
              <DT><A HREF=https://example.org ADD_DATE='1600000000'>Home</A>
              <DT><H3>Research &amp; Reference</H3>
              <DL><p>
                <DT><H3>Nested</H3>
                <DL><p>
                  <DT><A ICON='ignored>icon' href='https://example.org/page?one=1&amp;two=2'>Title &lt;3</A>
                  <DT><A HREF="javascript:void(0)">Local script</A>
                  <!-- <DT><A HREF="https://example.org/comment">Comment</A> -->
                </DL>
              </DL>
            </DL>
            """);
        using var device = Importer();

        var imported = device.Query(new ReadPortabilityFile(PortabilityAction.ImportBookmarks, new Uri(path).AbsoluteUri));
        var space = Assert.Single(imported.Spaces);
        Assert.Equal([("Research & Reference", null), ("Nested", "Research & Reference")], FoldersOf(space));
        Assert.Equal([
            ("Home", TabPlacement.Saved, "https://example.org", null),
            ("Title <3", TabPlacement.Saved, "https://example.org/page?one=1&two=2", "Nested")
        ], TabsOf(space));
    }

    [Fact]
    public void ACrestBookmarkExportReadsBackAsSavedTabsInItsOriginalSpaces() {
        var session = SavedSession().Document["session"]!;
        using var device = new TestDevice(session);
        var window = device.Showing(session);
        var original = Assert.Single(ReadBrowserData(ImportFixture("archive-current", "data.json")));
        device.Send(new ImportSpaces(device.Workspace, window, [original, original with {
            Id = Guid.NewGuid(), Settings = original.Settings with { Name = "Other Space" }
        }]));
        var document = device.Query(new ExportWorkspace(device.Workspace, ExportFormat.Bookmarks));
        using var folder = new BrowserDataFolder();
        var path = folder.Write(ExportFormat.Bookmarks.FileName, Encoding.UTF8.GetString(document.Contents));

        var imported = device.Query(new ReadPortabilityFile(PortabilityAction.ImportBookmarks, new Uri(path).AbsoluteUri));
        var spaces = imported.Spaces.TakeLast(2).ToArray();
        Assert.Equal(["Portable Work", "Other Space"], spaces.Select(space => space.Settings.Name));
        Assert.All(spaces, space => {
            Assert.Equal(FoldersOf(original), FoldersOf(space));
            Assert.Equal([
                ("Private URL", TabPlacement.Saved, "https://example.com/private#section", null),
                ("Reference", TabPlacement.Saved, "https://developer.apple.com/documentation/webkit", "WebKit")
            ], TabsOf(space));
        });
    }
}
