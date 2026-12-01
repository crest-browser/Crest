using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The Spaces a chosen file will add, and what to say once the core has accepted them.
public sealed record DataPortabilityImport(IReadOnlyList<SpaceState> Spaces, string Message);

#endregion

/// Reads a file address returned by the system's Open dialog. Applying the Spaces is a separate intent.
public sealed record ReadPortabilityFile(PortabilityAction Action, string Address) : Query<DataPortabilityImport> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override DataPortabilityImport Answer(CrestApp app) => Action.Read(app.Portability, Address);

    #endregion
}
