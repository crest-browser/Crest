namespace CrestCore.Application;

/// The room a window has for pinned tabs in one Space: the `Held` tabs the
/// Space's sidebar shows pinned, and the `Capacity` its layout has places for.
internal sealed record PinRoom(int Held, int Capacity) {
    #region Variables

    /// How many more tabs may be pinned beside those held: below nothing for a
    /// Space that holds more than the layout has places for.
    public int Left => Capacity - Held;

    #endregion

    #region Actions - Room

    /// Whether `more` tabs may be pinned beside those held. A Space that holds
    /// more than the layout has places for keeps them, and takes no other.
    public bool Holds(int more) => more <= 0 || more <= Left;

    #endregion
}
