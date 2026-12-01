using System.Globalization;
using System.Net;
using System.Text.RegularExpressions;

using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

internal static partial class BookmarkFile {
    #region Types

    private sealed record BookmarkedSpace(string Name, BookmarkDraft Draft);
    private sealed record Heading(string Title, bool MarksSpace);

    #endregion

    #region Static Variables

    private const string ImportedBookmarks = "Imported Bookmarks";
    private const string HtmlAttributes = """(?:"[^"]*"|'[^']*'|[^"'<>])*""";
    private const RegexOptions HtmlOptions = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;

    #endregion

    #region Actions - Reading

    /// Reads saved tabs and nested folders without opening the HTML. A top-level folder with Crest's Space marker
    /// becomes its own Space. A standard bookmark link has no pinning information, so all links become saved tabs.
    public static IReadOnlyList<SpaceState> Read(byte[] contents, IIdSource ids, DateTimeOffset now) {
        if (contents.Length > MaximumBytes) throw new Rejected(new BookmarksTooLarge());
        using var stream = new MemoryStream(contents, writable: false);
        using var reader = new StreamReader(stream);
        try {
            return ReadHtml(reader.ReadToEnd(), ids, now);
        } catch (RegexMatchTimeoutException) {
            throw new Rejected(new BookmarksUnrecognized());
        }
    }

    private static IReadOnlyList<SpaceState> ReadHtml(string html, IIdSource ids, DateTimeOffset now) {
        var general = new BookmarkedSpace(ImportedBookmarks, new BookmarkDraft());
        var spaces = new List<BookmarkedSpace> { general };
        var current = general;
        var folders = new Stack<Guid?>();
        Heading? heading = null;
        bool hasList = false;
        for (var token = HtmlTokens().Match(html); token.Success; token = token.NextMatch()) {
            if (token.Groups["folder"].Success) {
                heading = new(WebUtility.HtmlDecode(token.Groups["title"].Value),
                    string.Equals(Attribute(token, SpaceAttribute), "true", StringComparison.OrdinalIgnoreCase));
            }
            if (token.Groups["list"].Success) {
                hasList = true;
                if (folders.Count > FolderTree.MaximumDepth + 1) throw new Rejected(new BookmarksOverLimits());
                Guid? parent = Parent(folders);
                if (heading is not null) {
                    if (folders.Count == 1 && heading.MarksSpace) {
                        var name = ImportText.Bounded(heading.Title, ImportedBookmarks, SpaceCustomization.MaximumNameLength);
                        if (name is null || spaces.Count > BrowserDataFile.MaximumSpaces) throw new Rejected(new BookmarksOverLimits());
                        current = new(name, new BookmarkDraft());
                        spaces.Add(current);
                    } else {
                        int depth = folders.Count(folder => folder is not null);
                        parent = current.Draft.AppendFolder(heading.Title, parent, depth);
                        if (parent is null) throw new Rejected(new BookmarksOverLimits());
                    }
                }
                folders.Push(parent);
                heading = null;
            }
            if (token.Groups["endList"].Success) {
                folders.TryPop(out _);
                if (folders.Count <= 1) current = general;
                heading = null;
            }
            if (token.Groups["link"].Success) {
                if (folders.Count > 0 && Attribute(token, "href") is { } address) {
                    string? added = Attribute(token, "add_date");
                    var date = long.TryParse(added, NumberStyles.Integer, CultureInfo.InvariantCulture, out long seconds)
                        ? ImportDate.FromUnixSeconds(seconds) : null;
                    current.Draft.AppendBookmark(WebUtility.HtmlDecode(token.Groups["title"].Value), address, Parent(folders), date ?? now);
                }
                heading = null;
            }
        }
        if (!hasList) throw new Rejected(new BookmarksUnrecognized());

        var imported = new List<SpaceState>();
        foreach (var space in spaces) {
            var materialized = space.Draft.Space(space.Name, "book.closed", SpaceAccent.Indigo, ids, now,
                BookmarkDraft.MaximumBookmarks, FolderTree.MaximumCount, out bool cut);
            if (cut) throw new Rejected(new BookmarksOverLimits());
            if (materialized is not null) imported.Add(materialized);
        }
        if (imported.Count > BrowserDataFile.MaximumSpaces) throw new Rejected(new BookmarksOverLimits());
        return imported.Count == 0 ? throw new Rejected(new BookmarksHaveNoLinks()) : imported;
    }

    private static Guid? Parent(Stack<Guid?> folders) => folders.TryPeek(out var parent) ? parent : null;

    private static string? Attribute(Match tag, string name) {
        var attributes = tag.Groups["attributes"];
        foreach (Match attribute in HtmlAttribute().Matches(attributes.Value)) {
            if (name.Equals(attribute.Groups["name"].Value, StringComparison.OrdinalIgnoreCase))
                return WebUtility.HtmlDecode(attribute.Groups["value"].Value);
        }
        return null;
    }

    // Recognize the Netscape format's list, heading and link elements. Consume comments and raw text
    // as single tokens so markup in them is never treated as bookmarks.
    [GeneratedRegex(
        """<!--[\s\S]*?(?:-->|\z)|<(?<raw>script|style)\b(?>""" + HtmlAttributes + """)>[\s\S]*?(?:</\k<raw>\s*>|\z)|""" +
        """<(?<folder>h3)\b(?<attributes>(?>""" + HtmlAttributes + """))>(?<title>[^<]*)</h3\s*>|""" +
        """<(?<link>a)\b(?<attributes>(?>""" + HtmlAttributes + """))>(?<title>[^<]*)</a\s*>|""" +
        """<(?<list>dl)\b(?>""" + HtmlAttributes + """)>|<(?<endList>/dl)\s*>|<(?>""" + HtmlAttributes + """)>""", HtmlOptions, 3000)]
    private static partial Regex HtmlTokens();

    [GeneratedRegex("""(?<name>[^\s=]+)(?:\s*=\s*(?:"(?<value>[^"]*)"|'(?<value>[^']*)'|(?<value>[^\s]+)))?""", HtmlOptions, 3000)]
    private static partial Regex HtmlAttribute();

    #endregion
}
