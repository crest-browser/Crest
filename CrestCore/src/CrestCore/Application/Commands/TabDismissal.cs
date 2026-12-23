using CrestCore.Contracts;

namespace CrestCore.Application;

/// Tabs a command turn lets go of in one Space, and the intent that does it.
/// `SpaceId`: The Space that holds the tabs.
/// `Intent`: What closes the tabs, or puts their pages away.
/// `Closing`: The tabs that leave the sidebar, whose pages must agree first.
/// `Unloading`: The tabs that stay in the sidebar and only let their pages go.
internal sealed record TabDismissal(Guid SpaceId, SessionIntent Intent, IReadOnlyList<Guid> Closing, IReadOnlyList<Guid> Unloading);
