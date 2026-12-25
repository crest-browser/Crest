import AppKit
import SwiftUI

/// Lays a finished download's place open to the hand, over the place that
/// shows its picture: a click opens the file, and a drag picks it up, its
/// very picture lifted from where it lies under the pointer, and hands the
/// file itself to wherever it is put down. A file put down nowhere that
/// takes it slides back to where it was picked up.
struct BrowserDownloadFilePickUp: NSViewRepresentable {
    // MARK: - Types

    /// What the hand does with the file.
    struct Hand {
        /// The button went down on the file or came up.
        var press: (Bool) -> Void = { _ in }
        var open: () -> Void = {}
        /// The file was picked up; its picture now travels with the
        /// pointer.
        var lift: () -> Void = {}
        /// The file was put down: handed on when something took it, or
        /// back in its place.
        var put: (_ isHandedOn: Bool) -> Void = { _ in }
    }

    /// Where the picture a place lifts lies in it
    /// (``SwiftUICore/View/browserDownloadPickUpPicture()``).
    struct PictureAnchor: PreferenceKey {
        static let defaultValue: Anchor<CGRect>? = nil

        static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
            value = value ?? nextValue()
        }
    }

    // MARK: - Variables

    /// The finished file at its destination.
    let fileURL: URL
    /// The file's picture as it shows.
    let picture: BrowserDownloadThumbnail
    /// Where the picture lies in this place.
    let pictureFrame: CGRect
    let hand: Hand

    // MARK: - Actions - Hosting

    func makeNSView(context: Context) -> BrowserDownloadFilePickUpView {
        let view = BrowserDownloadFilePickUpView()
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: BrowserDownloadFilePickUpView, context: Context) {
        view.fileURL = fileURL
        view.pictureFrame = pictureFrame
        view.hand = hand
        // A picture its card gives a size to is drawn at the size it lies
        // at; one of its own size is drawn whole and fitted to its place.
        let size = picture.style.frame == nil ? pictureFrame.size : nil
        let picture = picture.frame(width: size?.width, height: size?.height)
        view.drawPicture = { scale in
            let renderer = ImageRenderer(content: picture.environment(\.displayScale, scale))
            renderer.scale = scale
            return renderer.nsImage
        }
    }
}
