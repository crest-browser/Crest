import Foundation
import UniformTypeIdentifiers

/// A file an agent gives a page, opened before the agent touches the page, so
/// one Crest can't read fails the call while the page is still as it was.
struct BrowserAgentUploadFile: Sendable {
    // MARK: - Static Variables

    static let maximumCount = 50
    static let maximumBytes: Int64 = 512 << 20
    /// How much of a file crosses to the page at once. Whole groups of three
    /// bytes, so no piece's base64 is padded.
    private static let pieceBytes = 3 << 20

    // MARK: - Variables

    let name: String
    let type: String
    let modified: Date
    private let bytes: Int64
    private let handle: FileHandle

    // MARK: - Initializers

    private init(path: String) throws(BrowserAgentFailure) {
        let expanded = (path as NSString).expandingTildeInPath
        guard expanded.hasPrefix("/") else { throw .invalidArguments("\(path) must be an absolute path.") }
        let url = URL(fileURLWithPath: expanded)
        do {
            // Opening a pipe or a device could wait forever, so what the path
            // is comes first.
            let values = try url.resolvingSymlinksInPath().resourceValues(
                forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey])
            guard values.isRegularFile == true else { throw BrowserAgentFailure.refused("\(path) isn’t a file.") }
            handle = try FileHandle(forReadingFrom: url)
            bytes = Int64(values.fileSize ?? 0)
            modified = values.contentModificationDate ?? .now
        } catch let failure as BrowserAgentFailure {
            throw failure
        } catch {
            throw .refused("Crest can’t read \(path): \(error.localizedDescription)")
        }
        name = url.lastPathComponent
        type = UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? ""
    }

    // MARK: - Actions - Reading

    /// Opens every file `paths` names, or none. macOS may ask the person
    /// whether Crest may use a protected folder and holds the open until they
    /// answer, so it happens away from the main thread.
    static func open(_ paths: [String]) async throws(BrowserAgentFailure) -> [Self] {
        guard (1...maximumCount).contains(paths.count) else {
            throw .invalidArguments("paths must name 1 to \(maximumCount) files.")
        }
        let opening = await Task.detached(priority: .userInitiated) { () -> Result<[Self], BrowserAgentFailure> in
            do throws(BrowserAgentFailure) {
                var files: [Self] = []
                for path in paths { files.append(try Self(path: path)) }
                return .success(files)
            } catch {
                return .failure(error)
            }
        }.value
        let files = try opening.get()
        guard files.reduce(0, { $0 + $1.bytes }) <= maximumBytes else {
            throw .refused("The files are larger than \(maximumBytes >> 20) MB together.")
        }
        return files
    }

    /// The next piece of the file in base64, or nil after the last.
    func nextPiece() async throws(BrowserAgentFailure) -> String? {
        let handle = handle
        let reading = await Task.detached(priority: .userInitiated) {
            Result { try handle.read(upToCount: Self.pieceBytes)?.base64EncodedString() }
        }.value
        do {
            guard let piece = try reading.get(), !piece.isEmpty else { return nil }
            return piece
        } catch {
            throw .refused("Crest couldn’t finish reading \(name): \(error.localizedDescription)")
        }
    }
}
