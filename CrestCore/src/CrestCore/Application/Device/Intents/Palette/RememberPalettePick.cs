using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

/// <summary>Records a palette operation after the host accepted it.</summary>
/// <param name="Origin">The Space and source from which the operation was picked.</param>
/// <param name="Text">The typed text the person picked it for.</param>
/// <param name="Destination">The destination that the ranker remembers.</param>
/// <param name="Address">The picked address when the destination is a page.</param>
public sealed record RememberPalettePick(PaletteOrigin Origin, string Text, PaletteDestination Destination, string? Address) : PaletteIntent {
    #region Actions - Remembering

    /// Checks the frozen origin, even when the host switched the window to another Space.
    internal override void Apply(Device device, DeviceTurn turn) {
        device.PaletteSource(Origin, turn.Pages, followsWindow: false, allowsLocked: false);
        if (Destination.Kind == PaletteDestinationKind.Address && Destination != PaletteDestination.Address(Address))
            throw new Rejected(new PaletteSourceChanged(Origin.WindowId));
        Record(device, turn.Now);
    }

    /// Records for an origin the current turn has already checked.
    internal void Record(Device device, DateTimeOffset now) =>
        device.RecordPaletteChoice(Origin.WindowId, Origin.SpaceId, Text, Destination, Address, now);

    #endregion
}
