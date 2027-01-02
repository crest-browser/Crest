import Foundation

extension URL {
    // MARK: - Variables

    /// Whether this address is the person's own development work, as the core
    /// answers it: a local file, a single-label host, a private or loopback
    /// address, a host under a local-only name, or a site the person named
    /// as development work, so developer mode turns on by itself.
    @MainActor var isLocalDevelopmentAddress: Bool {
        let question = LocalDevelopmentAddress(
            scheme: scheme, host: host(percentEncoded: false),
            developmentHosts: BrowserAppPreferenceStore.shared.developmentHosts)
        return (try? CrestCore.answer(question))?.isLocal ?? false
    }
}
