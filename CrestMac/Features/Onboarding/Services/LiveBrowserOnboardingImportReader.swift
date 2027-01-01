import Foundation

/// Reads the profile data in the core and counts passwords on this Mac.
struct LiveBrowserOnboardingImportReader: BrowserOnboardingImportReading {
    // MARK: - Variables

    let core: CrestCore

    func read(
        _ payload: BrowserDetectedImportPayload
    ) async throws -> BrowserOnboardingImportReadOutput {
        let passwordCandidates = await Self.passwordCandidates(in: payload)
        try Task.checkCancellation()

        let query = ReadImport(source: payload.application, profiles: payload.profiles)
        let core = self.core
        let imported = try await Task.detached(priority: .userInitiated) { try core.query(query) }.value
        try Task.checkCancellation()

        return BrowserOnboardingImportReadOutput(
            imported: imported.spaces,
            passwordCandidates: passwordCandidates,
            extensions: imported.extensions,
            leftOut: imported.leftOut
        )
    }

    // MARK: - Actions - Passwords

    /// The passwords the browser keeps, or none when its password stores
    /// can't be read, so its Spaces and tabs still come in for review.
    private static func passwordCandidates(
        in payload: BrowserDetectedImportPayload
    ) async -> [BrowserPasswordImportCandidate] {
        guard payload.application.suppliesPasswords else { return [] }
        do {
            return try await BrowserPasswordImportReader.candidates(
                from: payload.passwordStores, application: payload.application)
        } catch {
            return []
        }
    }
}
