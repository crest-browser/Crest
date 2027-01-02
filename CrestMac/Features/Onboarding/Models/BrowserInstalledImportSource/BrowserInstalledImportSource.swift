import AppKit

/// What an installed browser keeps, as the core found it in its data folder.
struct BrowserDetectedImportPayload: Equatable, Sendable {
    let application: ImportSource
    let profiles: [ImportProfile]
    var passwordStores: [ImportPasswordStore] = []

    /// `data`, which the core found for `application`.
    init(application: ImportSource, data: ImportData) {
        self.application = application
        profiles = data.profiles
        passwordStores = data.passwordStores
    }

    init(application: ImportSource, profiles: [ImportProfile], passwordStores: [ImportPasswordStore] = []) {
        self.application = application
        self.profiles = profiles
        self.passwordStores = passwordStores
    }
}

/// A browser setup can import from: one Crest knows, or another browser built
/// on Chromium that setup found by looking, which reads as `ImportSource.otherChromium`
/// under its own name.
struct BrowserInstalledImportSource: Identifiable {
    // MARK: - Variables

    let application: ImportSource
    let applicationURL: URL
    /// What the core found in the browser's data folder, or nil until setup
    /// reads it: when the person scans, or chooses this browser and goes on.
    let detectedPayload: BrowserDetectedImportPayload?
    /// The name the browser goes by.
    let title: String

    var id: URL { applicationURL }

    /// Whether this process may already read every file the core found,
    /// without asking the person for access to the data folder.
    var hasReadableDetectedData: Bool {
        guard let detectedPayload else { return false }
        let paths =
            detectedPayload.profiles.flatMap { profile in
                [profile.bookmarksPath, profile.sessionPath].compactMap { $0 }
            } + detectedPayload.passwordStores.map(\.path)
        return !paths.isEmpty
            && paths.allSatisfy {
                FileManager.default.isReadableFile(atPath: $0)
            }
    }

    // MARK: - Initializers

    init(
        application: ImportSource, applicationURL: URL, detectedPayload: BrowserDetectedImportPayload? = nil,
        title: String? = nil
    ) {
        self.application = application
        self.applicationURL = applicationURL
        self.detectedPayload = detectedPayload
        self.title = title ?? application.title
    }

    // MARK: - Actions - Drawing

    /// The browser's own app icon as a PNG, drawn `side` pixels wide.
    @MainActor
    func iconPNG(side: Int) -> Data? {
        guard
            let bitmap = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: bitmap)
        else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        context.imageInterpolation = .high
        NSWorkspace.shared.icon(forFile: applicationURL.path)
            .draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        return bitmap.representation(using: .png, properties: [:])
    }

    // MARK: - Actions - Reading

    /// This browser with `payload`, what the core found in its data folder.
    func detecting(_ payload: BrowserDetectedImportPayload) -> BrowserInstalledImportSource {
        BrowserInstalledImportSource(
            application: application, applicationURL: applicationURL, detectedPayload: payload,
            title: title)
    }
}
