using CrestCore.Application;

namespace CrestCore.Contracts;

/// Reads a chosen profile from a known installation, resolving its files inside the core.
public sealed record ReadInstalledImport(ImportSource Source, string ProfileId) : Query<ImportedSpaces> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override ImportedSpaces Answer(CrestApp app) {
        var portability = app.Portability;
        var browser = InstalledBrowser.Of(Source);
        foreach (var (id, profile, boundary) in portability.Installed.Profiles(browser))
            if (id == ProfileId)
                return browser.Read([profile], portability.Names(Source), portability.Ids, portability.Clock.Now, boundary,
                    readsExtensions: !app.Device.Platform.Prompts.AnswersOnlyThroughWindows);
        throw new Rejected(new FileUnreadable());
    }

    #endregion
}
