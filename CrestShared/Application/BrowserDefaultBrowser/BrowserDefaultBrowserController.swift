import Foundation
import Observation

@Observable
@MainActor
final class BrowserDefaultBrowserController {
    typealias StatusCheck = @MainActor () throws -> Bool
    typealias DefaultRequest = @MainActor () async throws -> Void
    typealias SettingsOpener = @MainActor () -> Void

    // MARK: - Variables

    private(set) var reading = DefaultBrowserReading.unchecked
    private(set) var message: String?
    private(set) var isWorking = false

    var request: DefaultBrowserRequest? {
        try? CrestCore.answer(
            DefaultBrowserPresentation(platform: BrowserPlatformDefaultBrowserSystem.platform, reading: reading)
        ).request
    }

    @ObservationIgnored private let statusCheck: StatusCheck
    @ObservationIgnored private let defaultRequest: DefaultRequest
    @ObservationIgnored private let settingsOpener: SettingsOpener

    // MARK: - Initializers

    init(
        statusCheck: @escaping StatusCheck =
            BrowserPlatformDefaultBrowserSystem.checkStatus,
        defaultRequest: @escaping DefaultRequest =
            BrowserPlatformDefaultBrowserSystem.requestDefault,
        settingsOpener: @escaping SettingsOpener =
            BrowserPlatformDefaultBrowserSystem.openSettings
    ) {
        self.statusCheck = statusCheck
        self.defaultRequest = defaultRequest
        self.settingsOpener = settingsOpener
    }

    // MARK: - Actions - Default Browser

    func refreshStatus() {
        do {
            reading = try statusCheck() ? .isDefault : .anotherBrowser
            message = nil
        } catch {
            reading = .indeterminate
            message = Self.userFacingDescription(for: error)
        }
    }

    func requestDefault() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }

        do {
            try await defaultRequest()
            refreshStatus()
        } catch {
            reading = .indeterminate
            message = Self.userFacingDescription(for: error)
        }
    }

    func openSystemSettings() {
        settingsOpener()
    }

    private static func userFacingDescription(for error: any Error) -> String {
        if let platformDescription =
            BrowserPlatformDefaultBrowserSystem.userFacingDescription(
                for: error
            )
        {
            return platformDescription
        }

        let message = error.localizedDescription.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        return message.isEmpty
            ? DefaultBrowserReading.indeterminate.detail.map { String(localized: $0) } ?? message
            : message
    }
}

extension BrowserDefaultBrowserController: DefaultBrowserRequestVisitor {
    func direct() {
        Task { await requestDefault() }
    }

    func systemSettings() {
        openSystemSettings()
    }
}
