import SwiftUI

extension BrowserAboutBuildInformation {
    // MARK: - Actions - About

    /// Only the host knows this build and the icon the person chose on this Mac.
    @MainActor func encode(into writer: inout WireWriter) {
        let icon = ImageRenderer(content: BrowserPlatformCurrentAppIcon().frame(width: 56, height: 56))
        icon.scale = 2
        let png = icon.cgImage.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) }
        AboutPageSnapshot(
            version: version, build: build, identifier: bundleIdentifier, icon: png?.base64EncodedString() ?? ""
        ).encode(into: &writer)
    }
}

extension BrowserOpenWebsiteAction {
    // MARK: - Actions - Release Notes

    @MainActor func openReleaseNotes() {
        Task { self(await BrowserReleasePage.current().url) }
    }
}

extension OpenSupportLink {
    // MARK: - Actions - Support

    /// The core accepted this link from the live About page. Keep its destination in the originating window.
    @MainActor func open(using action: BrowserOpenWebsiteAction?) throws {
        guard let action, let destination = URL(string: link.url) else {
            throw WireError.malformed("Unavailable support link")
        }
        action(destination)
    }
}
