import Foundation

/// Engine payloads remain local, opaque and outside the portable session/sync
/// document. A renderer must never receive another engine's serialized state.
struct BrowserEngineInteractionState: Codable, Equatable {
    private static let magic = Data("CRESTPAGE1\0".utf8)

    /// The version WebKit's history is written with. Apple ships WebKit in
    /// lockstep with the system, so the system build identifies the writer,
    /// and WebKit only promises to read back what its own build wrote.
    static var webKitVersion: String { ProcessInfo.processInfo.operatingSystemVersionString }

    let engine: BrowserEngineImplementation.Family
    let version: String
    let payload: Data

    func encoded() -> Data? {
        guard !payload.isEmpty, let body = try? JSONEncoder().encode(self) else { return nil }
        return Self.magic + body
    }

    /// True when `data` names the engine and version that saved it, so that
    /// engine decides whether a restore may read it.
    static func isTagged(_ data: Data) -> Bool {
        data.starts(with: magic)
    }

    /// What an engine saved, with the engine and version that saved it; nil
    /// for bytes that name none.
    static func decode(_ data: Data) -> Self? {
        guard isTagged(data) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data.dropFirst(magic.count))
    }

    static func payload(_ data: Data, engine: BrowserEngineImplementation.Family, version: String) -> Data? {
        if isTagged(data) {
            guard let state = decode(data),
                state.engine == engine, engine.restoresHistoryFromOtherVersions || state.version == version,
                !state.payload.isEmpty
            else { return nil }
            return state.payload
        }
        return nil
    }
}
