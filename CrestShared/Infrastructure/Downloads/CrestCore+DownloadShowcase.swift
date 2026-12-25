import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

extension CrestCore {
    // MARK: - Types

    /// A finished file the showcase keeps: its name, how long ago it arrived
    /// and the bytes it holds.
    private struct ShowcaseFile {
        let filename: String
        let secondsAgo: TimeInterval
        let write: (URL) -> Void
    }

    // MARK: - Actions - Showcase

    /// Records finished downloads from the past weeks, an image, a document
    /// and notes among them, and an active one, for a showcase session.
    func addShowcaseDownloads(profileID: UUID) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("Crest Showcase Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        var intents: [any Intent] = []
        for file in Self.showcaseFiles {
            let url = directory.appendingPathComponent(file.filename)
            file.write(url)
            let bytes = Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
            let downloadID = UUID()
            intents += [
                BeginDownload(
                    downloadID: downloadID, profileID: profileID, filename: file.filename,
                    createdAt: .now.addingTimeInterval(-file.secondsAgo), isAcknowledged: file.secondsAgo > 600),
                SetDownloadDestination(
                    downloadID: downloadID, destination: url.absoluteString, filename: file.filename),
                FinishDownload(downloadID: downloadID, finalByteCount: bytes),
            ]
        }

        let activeID = UUID()
        let activeURL = directory.appendingPathComponent("Crest Design Review.pdf")
        intents += [
            BeginDownload(
                downloadID: activeID, profileID: profileID, filename: activeURL.lastPathComponent, createdAt: .now,
                isAcknowledged: false),
            SetDownloadDestination(
                downloadID: activeID, destination: activeURL.absoluteString, filename: activeURL.lastPathComponent),
            RecordDownloadTransfer(
                downloadID: activeID,
                telemetry: DownloadTelemetry(
                    bytesReceived: 8_388_608, totalBytes: 13_107_200, bytesPerSecond: 1_572_864,
                    estimatedTimeRemaining: 3, isPaused: false),
                progress: 0.64),
        ]
        for intent in intents {
            _ = try? send(intent)
        }
    }

    // MARK: - Actions - Showcase Files

    private static let showcaseFiles = [
        ShowcaseFile(filename: "Crest Verification Notes.txt", secondsAgo: 90) { url in
            try? Data("Crest download verification fixture\n".utf8).write(to: url, options: .atomic)
        },
        ShowcaseFile(filename: "Atlas moodboard.png", secondsAgo: 3_600 * 3) { url in
            writeShowcaseImage(
                to: url, colors: [(0.95, 0.76, 0.31), (0.19, 0.37, 0.6), (0.84, 0.41, 0.31), (0.43, 0.55, 0.41)])
        },
        ShowcaseFile(filename: "Launch plan.pdf", secondsAgo: 3_600 * 27) { url in
            writeShowcaseDocument(to: url)
        },
        ShowcaseFile(filename: "Interview notes.md", secondsAgo: 86_400 * 2) { url in
            let notes = "# Interview notes\n\n- Wants one place for everything they kept\n- Finds files by day\n"
            try? Data(notes.utf8).write(to: url, options: .atomic)
        },
        ShowcaseFile(filename: "Brand palette.png", secondsAgo: 86_400 * 4) { url in
            writeShowcaseImage(
                to: url, colors: [(0.08, 0.14, 0.23), (0.95, 0.94, 0.9), (0.95, 0.76, 0.31), (0.31, 0.56, 0.88)])
        },
        ShowcaseFile(filename: "Audience survey.csv", secondsAgo: 86_400 * 9) { url in
            let rows = "respondent,segment,score\n1,teams,9\n2,students,8\n3,teams,10\n"
            try? Data(rows.utf8).write(to: url, options: .atomic)
        },
        ShowcaseFile(filename: "Offsite photos.png", secondsAgo: 86_400 * 19) { url in
            writeShowcaseImage(
                to: url, colors: [(0.55, 0.75, 0.6), (0.38, 0.66, 0.85), (0.93, 0.91, 0.86), (0.2, 0.44, 0.26)])
        },
    ]

    /// A picture of four bands of `colors`, as a photo or palette might be.
    private static func writeShowcaseImage(to url: URL, colors: [(CGFloat, CGFloat, CGFloat)]) {
        let size = CGSize(width: 480, height: 320)
        guard
            let context = CGContext(
                data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        let bandWidth = size.width / CGFloat(colors.count)
        for (index, color) in colors.enumerated() {
            context.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: 1)
            context.fill(CGRect(x: CGFloat(index) * bandWidth, y: 0, width: bandWidth, height: size.height))
        }
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 0.85)
        context.fillEllipse(in: CGRect(x: size.width * 0.62, y: size.height * 0.55, width: 90, height: 90))
        guard let image = context.makeImage(),
            let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else { return }
        CGImageDestinationAddImage(destination, image, nil)
        CGImageDestinationFinalize(destination)
    }

    /// A one-page document of a heading and lines of text, drawn as blocks.
    private static func writeShowcaseDocument(to url: URL) {
        var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let context = CGContext(url as CFURL, mediaBox: &mediaBox, nil) else { return }
        context.beginPDFPage(nil)
        context.setFillColor(red: 0.19, green: 0.37, blue: 0.6, alpha: 1)
        context.fill(CGRect(x: 0, y: 712, width: 612, height: 80))
        context.setFillColor(red: 0.08, green: 0.14, blue: 0.23, alpha: 1)
        context.fill(CGRect(x: 56, y: 640, width: 320, height: 28))
        context.setFillColor(red: 0.8, green: 0.82, blue: 0.86, alpha: 1)
        for line in 0..<14 {
            let width: CGFloat = line % 4 == 3 ? 300 : 500
            context.fill(CGRect(x: 56, y: 590 - CGFloat(line) * 30, width: width, height: 10))
        }
        context.setFillColor(red: 0.95, green: 0.76, blue: 0.31, alpha: 1)
        context.fill(CGRect(x: 56, y: 96, width: 500, height: 60))
        context.endPDFPage()
        context.closePDF()
    }
}
