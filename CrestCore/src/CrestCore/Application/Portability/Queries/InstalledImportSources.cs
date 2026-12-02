using CrestCore.Application;

namespace CrestCore.Contracts;

/// Lists known browser data folders by existence, without examining any profile.
public sealed record InstalledImportSources() : Query<IReadOnlyList<ImportSource>> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override IReadOnlyList<ImportSource> Answer(CrestApp app) => app.Portability.Installed.Sources();

    #endregion
}
