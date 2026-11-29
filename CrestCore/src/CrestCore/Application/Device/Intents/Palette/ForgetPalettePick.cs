using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

#region Types

/// <summary>The requested history entry no longer belongs to the palette's Space.</summary>
/// <param name="SpaceId">The Space whose history the intent searched.</param>
public sealed record PaletteHistoryUnavailable(Guid SpaceId) : Rejection;

#endregion

/// <summary>Removes a result from history and clears its learned picks in one turn.</summary>
/// <param name="Origin">The origin that supplied the result.</param>
/// <param name="Destination">The learned destination to forget, when it has one.</param>
/// <param name="HistoryAddress">The entry to remove from history, when the result belongs there.</param>
public sealed record ForgetPalettePick(PaletteOrigin Origin, PaletteDestination? Destination, string? HistoryAddress) : Intent {
    #region Actions - Routing

    /// Checks access before removing history and clearing the learned picks.
    internal override IReadOnlyList<Change> Route(CrestApp app) => app.Turn(changes => {
        var (_, workspace, space) = app.Device.PaletteSource(Origin, app.Pages, followsWindow: true, allowsLocked: false);
        if (HistoryAddress is { } address) {
            var session = workspace.Current;
            var owner = session.RecordsOwner(space);
            if (workspace.IsLocked(owner)) throw new Rejected(new SpaceLocked(owner.Id));
            var normalized = new WebAddress(address).Normalized;
            if (normalized is null || !session.GroupHistory(space).Any(entry => entry.Url == normalized)
                || Destination is not null && Destination != PaletteDestination.Address(address))
                throw new Rejected(new PaletteHistoryUnavailable(space.Id));
            new RemoveHistoryAddress(workspace.WorkspaceId, space.Id, address).Commit(app, changes);
        }
        if (Destination is { } destination) app.Device.ForgetPaletteChoices(Origin.WindowId, space.Id, destination);
    });

    #endregion
}
