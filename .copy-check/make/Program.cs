// Makes a large made-up library whose copy for older versions is owed: make <folder> <seed session.sqlite> <Spaces>
using CrestCore.Application; using CrestCore.Contracts;
string dir = args[0]; int spaces = int.Parse(args[2]);
Directory.CreateDirectory(dir); File.Copy(args[1], Path.Combine(dir, "session.sqlite"), true);
var storage = SessionStorage.Open(dir, WindowButtonsRule.Caption, _ => { }, out var loaded, out _);
var first = loaded.Session!.Spaces.First(s => s.History.Count > 0 && s.Tabs.Count > 0); var now = DateTimeOffset.UtcNow;
SpaceState Made(int s) => first with { Id = s == 0 ? first.Id : Guid.NewGuid(), Settings = first.Settings with { Name = "Space " + s }, Folders = [], SplitGroups = [], ArchivedTabs = [],
  Tabs = [.. Enumerable.Range(0, 60).Select(i => first.Tabs[0] with { Id = Guid.NewGuid(), Title = $"Page {i} of Space {s}", CustomTitle = null, Url = $"https://site{i}.example.com/{s}/{i}", SavedUrl = null, Placement = TabPlacement.Current, FolderId = null, SplitGroupId = null })],
  History = [.. Enumerable.Range(0, 5000).Select(i => first.History[0] with { Id = Guid.NewGuid(), Url = $"https://site{i % 397}.example.com/visit/{s}/{i}/an-article-with-a-long-address?page={i}", Title = $"Visited page {i} with a title of usual length" })] };
var session = loaded.Session with { Spaces = [.. Enumerable.Range(0, spaces).Select(Made)], DefaultSpaceId = first.Id };
var journal = loaded.Journal!.Stage(session, SyncDeletionReason.ExplicitDelete, 0);
storage.Save(session, 1, journal); storage.Dispose(); // the copy now holds it whole
storage = SessionStorage.Open(dir, WindowButtonsRule.Caption, _ => { }, out loaded, out _);
session = loaded.Session! with { Spaces = [.. loaded.Session.Spaces.Select((s, i) => i == 0 ? s with { History = [.. s.History.Skip(1)] } : s)] };
storage.Save(session, 1, loaded.Journal!.Stage(session, SyncDeletionReason.ExplicitDelete, 0)); // a visit removed: the copy is owed
Console.WriteLine($"{session.Spaces.Count} Spaces, {loaded.Journal.RecordCount} records, journal {loaded.Journal.Read().Length >> 20} MB"); Console.Out.Flush();
Environment.Exit(0);
