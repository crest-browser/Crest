import Foundation
import UniformTypeIdentifiers

/// An export names its file, supplies its bytes and describes its save panel and failure.
@MainActor
struct BrowserPageExport {
    // MARK: - Static Variables

    static let pdf = Self(
        pathExtension: "pdf", contentType: .pdf, title: "Export Page as PDF", prompt: "Export",
        failure: "The page couldn’t be exported."
    ) { page in try await page.pdfData() }

    // MARK: - Variables

    let pathExtension: String
    let contentType: UTType
    let title: LocalizedStringResource
    let prompt: LocalizedStringResource
    let failure: LocalizedStringResource
    let data: @MainActor (BrowserPlatformPage) async throws -> Data

    // MARK: - Actions - Archives

    /// The page's engine specifies the archive it can both produce and reopen.
    static func archive(_ format: BrowserPageArchiveFormat) -> Self {
        Self(
            pathExtension: format.pathExtension, contentType: format.contentType, title: "Save Page as Web Archive",
            prompt: "Save", failure: "The page couldn’t be saved as a web archive."
        ) { page in try await page.enginePage.export(format.exportFormat) }
    }
}
