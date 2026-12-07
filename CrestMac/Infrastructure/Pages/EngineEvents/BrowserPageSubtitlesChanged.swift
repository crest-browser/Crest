import Foundation

/// The Page Subtitles the page's floated video shows changed: the lines it
/// shows now, or none.
struct BrowserPageSubtitlesChanged: BrowserPageEngineEvent {
    // MARK: - Types

    /// The bridge's message: each line's runs, with the colour as the page's
    /// inline CSS spells it.
    private struct WirePayload: Decodable {
        let lines: [[WireRun]]
    }

    private struct WireRun: Decodable {
        let text: String
        let color: String?
        let italic: Bool?
        let bold: Bool?
        let underline: Bool?
    }

    // MARK: - Variables

    let text: BrowserPageSubtitleText

    // MARK: - Initializers

    /// Reads the bridge's message, which is the lines as runs, or the lines
    /// as one plain string in no style. A colour other than `rgb()` or
    /// `rgba()` leaves its run in the person's caption colour; any other body
    /// is not a report.
    init?(body: Any) {
        if let lines = body as? String {
            text = BrowserPageSubtitleText(plain: lines)
            return
        }
        guard JSONSerialization.isValidJSONObject(body),
            let data = try? JSONSerialization.data(withJSONObject: body),
            let payload = try? JSONDecoder().decode(WirePayload.self, from: data)
        else { return nil }
        text = BrowserPageSubtitleText(
            lines: payload.lines.map { line in
                line.map { run in
                    BrowserPageSubtitleText.Run(
                        text: run.text, color: run.color.flatMap(BrowserPageSubtitleText.Color.init(css:)),
                        italic: run.italic ?? false, bold: run.bold ?? false, underline: run.underline ?? false)
                }
            })
    }

    // MARK: - Actions - Page

    func apply(to page: BrowserPage) {
        BrowserPictureInPicturePresenter.showSubtitles(text, from: page)
    }
}
