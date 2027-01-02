// MARK: - Types

struct BrowserOnboardingImportReadOutput: Sendable {
    /// The Spaces the core read, with new identities.
    let imported: [SpaceState]
    let passwordCandidates: [BrowserPasswordImportCandidate]
    /// The extensions each Space offers to install, for the browsers that
    /// keep them where Crest reads them.
    var extensions: [ImportSpaceExtensions] = []
    /// What the browser held that the import cannot bring, and why.
    var leftOut: [ImportLeftOut] = []
}

protocol BrowserOnboardingImportReading: Sendable {
    func read(
        _ payload: BrowserDetectedImportPayload
    ) async throws -> BrowserOnboardingImportReadOutput
}
