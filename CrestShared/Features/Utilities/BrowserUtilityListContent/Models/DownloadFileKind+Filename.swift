import Foundation

extension DownloadFileKind {
    /// The core's kind that lists the extension of the file named `filename`,
    /// for a picture drawn from the name alone.
    init(filename: String) {
        let pathExtension = (filename as NSString).pathExtension.lowercased()
        self = Self.all.first { $0.extensions.contains(pathExtension) } ?? .document
    }
}
