import Foundation

extension DownloadState {
    /// The file the download writes, once a destination is known.
    var destinationURL: URL? {
        destination.flatMap(URL.init(string:))
    }

    /// The finished file, where it still stands at its destination.
    var finishedFileURL: URL? {
        guard phase.isComplete, let destinationURL, destinationURL.isFileURL,
            FileManager.default.fileExists(atPath: destinationURL.path)
        else { return nil }
        return destinationURL
    }
}
