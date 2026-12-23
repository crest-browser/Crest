using CrestCore.Contracts;

namespace CrestCore.Application;

/// A menu's row that waits for the platform to ask the pages it closes, before
/// `ContinueRun` finishes it. Nothing keeps one across a launch.
/// `Id`: Names the run to the platform.
/// `Entry`: The row as the person chose it.
/// `AskedTabIds`: The tabs whose pages the platform asks.
internal sealed record PendingRun(Guid Id, ChooseMenuEntry Entry, IReadOnlySet<Guid> AskedTabIds);
