import Foundation

extension PlatformActionRequested {
    // MARK: - Static Variables

    /// Who opens the settings links the core asks to show, with the window
    /// it names, which may be nil or a Quick Window's.
    @MainActor private static let settingsLinkFollowers = CrestCore.Followers<(SettingsLink, UUID?)>()

    // MARK: - Actions - Following

    /// Calls `handler` with each settings link the core asks the app to show,
    /// and the window it names, once the batch that asked is applied. The
    /// registration lasts as long as `owner`.
    @MainActor static func followSettingsLinks(
        _ owner: AnyObject, _ handler: @escaping @MainActor (SettingsLink, UUID?) -> Void
    ) {
        settingsLinkFollowers.follow(owner) { handler($0.0, $0.1) }
    }

    // MARK: - Actions - Applying

    /// The Apple apps perform only `OpenSettingsLink` so far; every other
    /// action waits until they adopt core-run commands. The link opens on the
    /// next main-queue turn, so whoever opens it may send intents of its own
    /// once this batch is applied.
    @MainActor func apply(to state: CoreState) {
        guard case .openSettingsLink(let value) = action else { return }
        let request = (value.link, windowID)
        Task { @MainActor in Self.settingsLinkFollowers.send([request]) }
    }
}
