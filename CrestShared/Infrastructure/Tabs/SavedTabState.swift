import Foundation

/// One tab's file of `SavedTabStates`: a frame around what the engine and the
/// core kept of its history, naming the address the tab showed and the system
/// build that wrote it.
struct SavedTabState {
    // MARK: - Static Variables

    private static let magic = Data("CRTS".utf8)
    /// The layouts Crest wrote; the first carried no history of the core's.
    private static let formats: ClosedRange<Int> = 1...2

    // MARK: - Variables

    let url: URL?
    /// The core's own history, as it archived it.
    let history: Data?
    private let osBuild: String
    private let interactionState: Data

    /// What the engine that wrote its part needs to bring the history back, as
    /// the core hands it to that engine; nil when this system can't read it.
    /// A part that names no engine is WebKit's, readable by its own build only.
    var engineState: (engine: EngineKind, state: Data)? {
        guard !interactionState.isEmpty else { return nil }
        if BrowserEngineInteractionState.isTagged(interactionState) {
            return BrowserEngineInteractionState.decode(interactionState).map { state in
                state.engine == .webKit ? (.webKit, interactionState) : (.chromium, state.payload)
            }
        }
        guard osBuild == BrowserEngineInteractionState.webKitVersion else { return nil }
        return BrowserEngineInteractionState(engine: .webKit, version: osBuild, payload: interactionState).encoded()
            .map { (.webKit, $0) }
    }

    // MARK: - Initializers

    /// Nil for bytes that are no such frame, or one cut short.
    init?(_ data: Data) {
        var rest = data
        func take(_ count: Int) -> Data? {
            guard rest.count >= count else { return nil }
            defer { rest = rest.dropFirst(count) }
            return rest.prefix(count)
        }
        func number(_ byteCount: Int) -> Int? {
            take(byteCount)?.reversed().reduce(0) { $0 << 8 | Int($1) }
        }
        guard take(Self.magic.count) == Self.magic, let format = number(2), Self.formats.contains(format),
            let buildLength = number(2), let addressLength = number(4),
            let historyLength = format == 1 ? 0 : number(4),
            let build = take(buildLength).flatMap({ String(data: $0, encoding: .utf8) }),
            let address = take(addressLength).flatMap({ String(data: $0, encoding: .utf8) }),
            let history = take(historyLength)
        else { return nil }
        osBuild = build
        url = URL(string: address)
        self.history = history.isEmpty ? nil : Data(history)
        interactionState = Data(rest)
    }
}
