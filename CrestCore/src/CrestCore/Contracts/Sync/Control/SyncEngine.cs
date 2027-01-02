namespace CrestCore.Contracts;

/// What carries this device's records to a cloud and back, and what it can do.
/// The core decides everything else, so an engine never knows of another.
///
/// An engine travels as its index in `All`, so `All` is append-only.
public sealed class SyncEngine {
    #region Static Variables

    /// Apple's sync engine, in the person's own iCloud.
    public static readonly SyncEngine ICloud = new(name: "icloud", choosesItsMoment: true);

    public static IReadOnlyList<SyncEngine> All { get; } = [ICloud];

    #endregion

    #region Variables

    public string Name { get; }

    /// Whether the engine sends by itself, when the system finds it a good
    /// moment, once it hears that something waits. The core has any other
    /// one sync at once.
    public bool ChoosesItsMoment { get; }

    #endregion

    #region Constructors

    internal SyncEngine(string name, bool choosesItsMoment) {
        Name = name;
        ChoosesItsMoment = choosesItsMoment;
    }

    #endregion
}
