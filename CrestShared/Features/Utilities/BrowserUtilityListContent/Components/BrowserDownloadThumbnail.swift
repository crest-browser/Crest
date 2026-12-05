import QuickLookThumbnailing
import SwiftUI

/// A download as its row or tile pictures it: the finished file's own
/// thumbnail as the system draws it, filling its frame, or its icon where it
/// has none; the
/// file's kind and progress while it arrives.
struct BrowserDownloadThumbnail: View {
    // MARK: - Types

    /// Where the picture stands: a row's icon or a tile's card.
    struct Style: Sendable {
        // MARK: - Static Variables

        /// A row's icon, as large as a tab's.
        static let row = Style(
            frame: CGSize(width: BrowserUtilityListMetrics.iconSize, height: BrowserUtilityListMetrics.iconSize),
            iconSize: BrowserUtilityListMetrics.iconSize, glyphSize: 17, cornerRadius: 5)
        /// A tile's card, which a thumbnail fills.
        static let tile = Style(frame: nil, iconSize: 44, glyphSize: 22, cornerRadius: 0)

        // MARK: - Variables

        /// The picture's size, or nil for the size its card gives it.
        let frame: CGSize?
        let iconSize: CGFloat
        let glyphSize: CGFloat
        /// The rounding of a thumbnail in a frame of its own, which edges
        /// it with a hairline; a card rounds and edges its own.
        let cornerRadius: CGFloat

        /// The size the system is asked to draw at.
        var requestSize: CGSize { frame ?? CGSize(width: 240, height: 168) }
    }

    /// A picture the system drew of the file, and whether it shows the
    /// file's contents or only its icon.
    private struct Picture {
        let image: CGImage
        let showsContents: Bool
    }

    /// The finished file as it stands at its destination: where, and when
    /// its contents last changed, so a file edited or replaced in place is
    /// drawn anew.
    private struct File: Hashable {
        let url: URL
        let modified: Date?
    }

    // MARK: - Static Variables

    /// The pictures already drawn, by file and its last change, size and
    /// scale, so a list shown again shows them at once rather than drawing
    /// them anew.
    @MainActor private static var drawn: [String: Picture] = [:]
    private static let drawnLimit = 200

    // MARK: - Variables

    let download: DownloadState
    let style: Style

    @Environment(\.displayScale) private var displayScale
    @State private var picture: Picture?

    var body: some View {
        content
            .frame(width: style.frame?.width, height: style.frame?.height)
            .frame(maxWidth: style.frame == nil ? .infinity : nil, maxHeight: style.frame == nil ? .infinity : nil)
            .task(id: file) {
                await draw()
            }
    }

    // MARK: - Actions - Drawing

    @ViewBuilder
    private var content: some View {
        let picture = picture ?? file.flatMap { Self.drawn[drawnKey(for: $0)] }
        if let picture, picture.showsContents {
            let shape = RoundedRectangle(cornerRadius: style.cornerRadius, style: .continuous)
            Image(decorative: picture.image, scale: displayScale)
                .resizable()
                .scaledToFill()
                // No narrower than its frame's proposal, and no wider: a
                // wide picture is cut to the frame rather than widening it,
                // from its top, where a document's first lines stand.
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                .clipShape(shape)
                .overlay {
                    if style.frame != nil {
                        shape.strokeBorder(CrestBrandTheme.line, lineWidth: CrestLayout.hairline)
                    }
                }
                .transition(.opacity)
        } else if let picture {
            Image(decorative: picture.image, scale: displayScale)
                .resizable()
                .scaledToFit()
                .frame(width: style.iconSize, height: style.iconSize)
                .transition(.opacity)
        } else {
            BrowserDownloadStatusIcon(item: download)
                .font(.system(size: style.glyphSize, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: style.iconSize, height: style.iconSize)
        }
    }

    /// The finished file, where it still stands at its destination.
    private var file: File? {
        guard download.phase.isComplete,
            let destinationURL = download.destinationURL,
            destinationURL.isFileURL,
            let attributes = try? FileManager.default.attributesOfItem(atPath: destinationURL.path)
        else { return nil }
        return File(url: destinationURL, modified: attributes[.modificationDate] as? Date)
    }

    private func drawnKey(for file: File) -> String {
        let modified = file.modified?.timeIntervalSinceReferenceDate ?? 0
        return "\(file.url.path)|\(modified)|\(style.requestSize.width)x\(style.requestSize.height)@\(displayScale)"
    }

    private func draw() async {
        guard let file else {
            picture = nil
            return
        }
        let key = drawnKey(for: file)
        if let drawn = Self.drawn[key] {
            picture = drawn
            return
        }
        let request = QLThumbnailGenerator.Request(
            fileAt: file.url, size: style.requestSize, scale: displayScale, representationTypes: .all)
        guard let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request),
            !Task.isCancelled
        else { return }
        let drawn = Picture(image: representation.cgImage, showsContents: representation.type == .thumbnail)
        if Self.drawn.count >= Self.drawnLimit { Self.drawn.removeAll() }
        Self.drawn[key] = drawn
        withAnimation(CrestMotion.contentState) {
            picture = drawn
        }
    }
}
