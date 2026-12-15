// Renders the Dock artwork of every app icon in CrestShared/Resources/CrestIcon
// into AppIconPreviews.xcassets. Run it from anywhere after changing an icon:
//
//     swift Scripts/render-dock-icons.swift
//
// Icon Composer exports the bare tile, edge to edge and in Display P3. macOS
// gives a compiled icon its margin and shadow, but draws an image an app sets
// itself as it is, so both are added here. Each scale is exported at its own
// size, as Icon Composer fits the light on an icon's edges to it: one drawn
// large and scaled down wears a rim far brighter than its neighbors'.
import AppKit
import ImageIO
import UniformTypeIdentifiers

struct RenderError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// An appearance the Dock shows icons in.
struct DockAppearance {
    // MARK: - Static Variables

    static let all = [
        DockAppearance(rendition: "Default", suffix: "DockLight"),
        DockAppearance(rendition: "Dark", suffix: "DockDark"),
    ]

    // MARK: - Variables

    /// Icon Composer's name for it.
    let rendition: String
    /// What its image sets' names end with.
    let suffix: String
}

/// How macOS lays out a 128-point icon, in points.
enum DockIconMetrics {
    static let side = 128
    static let tileInset = 12
    static let tileSide = 104
    static let shadowDrop: CGFloat = 1.25
    static let shadowBlur: CGFloat = 5
    static let shadowOpacity: CGFloat = 0.25
    /// The macOS release whose Liquid Glass the icons wear.
    static let designGeneration = "27"
    /// Each scale's file, as the image sets name them.
    static let files = [(scale: 1, name: "icon.png"), (scale: 2, name: "icon@2x.png")]
}

struct DockIconRenderer {
    // MARK: - Variables

    private let resources: URL
    private let exporter: URL
    private let scratch: URL

    // MARK: - Initializers

    init(repository: URL, scratch: URL) throws {
        resources = repository.appending(path: "CrestShared/Resources")
        self.scratch = scratch
        let developer = try Self.run(URL(filePath: "/usr/bin/xcode-select"), ["--print-path"])
        exporter = URL(filePath: developer.trimmingCharacters(in: .whitespacesAndNewlines))
            .deletingLastPathComponent()
            .appending(path: "Applications/Icon Composer.app/Contents/Executables/ictool")
        guard FileManager.default.isExecutableFile(atPath: exporter.path) else {
            throw RenderError(message: "Icon Composer is missing from the selected Xcode: \(exporter.path)")
        }
    }

    // MARK: - Actions - Rendering

    func renderAll() throws {
        let icons = try FileManager.default.contentsOfDirectory(
            at: resources.appending(path: "CrestIcon"), includingPropertiesForKeys: nil
        )
        .filter { $0.pathExtension == "icon" }
        .sorted { $0.lastPathComponent < $1.lastPathComponent }
        for icon in icons {
            for appearance in DockAppearance.all { try render(icon, in: appearance) }
        }
    }

    private func render(_ icon: URL, in appearance: DockAppearance) throws {
        let name = icon.deletingPathExtension().lastPathComponent + appearance.suffix
        let imageSet = resources.appending(path: "AppIconPreviews.xcassets/\(name).imageset")
        guard FileManager.default.fileExists(atPath: imageSet.path) else {
            throw RenderError(message: "There is no image set for \(name).")
        }
        for file in DockIconMetrics.files {
            let tile = try exportTile(of: icon, in: appearance, scale: file.scale)
            try write(compose(tile, scale: file.scale), to: imageSet.appending(path: file.name))
        }
        print(name)
    }

    /// The tile alone, at exactly the pixels it fills.
    private func exportTile(of icon: URL, in appearance: DockAppearance, scale: Int) throws -> CGImage {
        let output = scratch.appending(path: "tile.png")
        try? FileManager.default.removeItem(at: output)
        let side = String(DockIconMetrics.tileSide * scale)
        _ = try Self.run(
            exporter,
            [
                icon.path, "--export-image", "--output-file", output.path, "--platform", "macOS",
                "--rendition", appearance.rendition, "--width", side, "--height", side, "--scale", "1",
                "--design-generation", DockIconMetrics.designGeneration,
            ])
        guard let source = CGImageSourceCreateWithURL(output as CFURL, nil),
            let tile = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw RenderError(message: "Icon Composer exported nothing for \(icon.lastPathComponent).") }
        return tile
    }

    /// The tile in macOS's icon margin over its shadow, converted to sRGB.
    private func compose(_ tile: CGImage, scale: Int) throws -> CGImage {
        let metrics = DockIconMetrics.self
        let pixels = metrics.side * scale
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { throw RenderError(message: "Could not create the icon's canvas.") }
        // Shadows are measured in pixels, whatever the context's scale.
        context.setShadow(
            offset: CGSize(width: 0, height: -metrics.shadowDrop * CGFloat(scale)),
            blur: metrics.shadowBlur * CGFloat(scale), color: CGColor(gray: 0, alpha: metrics.shadowOpacity))
        let inset = metrics.tileInset * scale
        let side = metrics.tileSide * scale
        context.draw(tile, in: CGRect(x: inset, y: inset, width: side, height: side))
        guard let image = context.makeImage() else { throw RenderError(message: "Could not draw the icon.") }
        return image
    }

    // MARK: - Actions - Files

    /// Writes `image` with its color profile, without which its colors would
    /// be read as another space's.
    private func write(_ image: CGImage, to url: URL) throws {
        guard
            let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { throw RenderError(message: "Could not write \(url.path).") }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw RenderError(message: "Could not write \(url.path).")
        }
    }

    /// What `tool` prints, or an error when it fails.
    private static func run(_ tool: URL, _ arguments: [String]) throws -> String {
        let process = Process()
        let output = Pipe()
        process.executableURL = tool
        process.arguments = arguments
        process.standardOutput = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw RenderError(message: "\(tool.lastPathComponent) failed for \(arguments.first ?? "").")
        }
        return String(decoding: data, as: UTF8.self)
    }
}

let scratch = FileManager.default.temporaryDirectory.appending(path: "crest-dock-icons-\(UUID().uuidString)")
do {
    let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: scratch) }
    try DockIconRenderer(repository: repository, scratch: scratch).renderAll()
} catch {
    FileHandle.standardError.write(Data("error: \(error.localizedDescription)\n".utf8))
    exit(1)
}
