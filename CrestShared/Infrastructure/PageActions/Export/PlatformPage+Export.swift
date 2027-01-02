import Foundation

extension BrowserPlatformPage {
    // MARK: - Actions - Export

    func exportPDF() {
        export(.pdf)
    }

    func exportWebArchive() {
        export(.archive(pageEngine.registration.archiveFormat))
    }

    private func export(_ document: BrowserPageExport) {
        save(document, named: live.suggestedFilename(pathExtension: document.pathExtension))
    }
}
