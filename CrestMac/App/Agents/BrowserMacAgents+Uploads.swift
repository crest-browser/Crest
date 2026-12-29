import Foundation

/// How an agent gives a page the person's files: it names a control of the
/// page that opens a file picker, and Crest answers that picker with the files
/// instead of showing it. A file reaches the page only once the page asked for
/// one because of this call; every other picker still goes to the person.
extension BrowserMacAgents {
    // MARK: - Types

    private struct Upload: Decodable {
        let tab: UUID
        let uid: String
        let paths: [String]
    }

    /// What the page asked for after the agent's click.
    private struct CaughtPicker: Decodable {
        /// A picker files can't answer, as the page script names it.
        enum Refusal: String, Decodable {
            case folder, system

            var failure: BrowserAgentFailure {
                switch self {
                case .folder: .folderPicker
                case .system: .systemPicker
                }
            }
        }

        let asked: Bool
        let multiple: Bool
        let refusal: Refusal?
    }

    // MARK: - Static Variables

    private static let uploadScriptTimeout = Duration.seconds(15)
    /// How long after the click the page may take to open its picker.
    private static let pickerGrace = Duration.seconds(5)

    // MARK: - Actions - Uploads

    func uploadFile(_ call: BrowserAgentCall) async throws(BrowserAgentFailure) -> AgentToolResult {
        let upload = try call.arguments(Upload.self)
        let files = try await BrowserAgentUploadFile.open(upload.paths)
        return try await serially(on: upload.tab) { () async throws(BrowserAgentFailure) -> AgentToolResult in
            let page = try await self.settledPage(for: upload.tab, call)
            let located = try await self.locate(upload.uid, on: page)
            let id = UUID()
            do throws(BrowserAgentFailure) {
                let _: Bool = try await self.answer(.catchFilePicker(for: id), on: page)
                try await self.press(upload.uid, at: located, on: page, tab: upload.tab, call)
                try await self.pickerCaught(for: id, takes: files.count, on: page)
                try await self.give(files, to: id, on: page, tab: upload.tab, call)
            } catch {
                _ = await page.enginePage.evaluate(
                    BrowserAgentPageScript.cancelUpload(id).source, in: .page, timeout: Self.uploadScriptTimeout)
                throw error
            }
            // The page may load another once it has the files.
            call.link.lastInput[upload.tab] = .now
            let names = files.map(\.name).joined(separator: ", ")
            let site = page.live.url.flatMap(URL.init(string:))?.host() ?? ""
            self.note(.uploadedFile, "\(site): \(names)", call)
            return .message("Gave the page \(names). Take a new snapshot to check that the page accepted it.")
        }
    }

    /// Clicks the control as `click` does, or presses it when it is a file
    /// input itself.
    private func press(
        _ uid: String, at located: Located, on page: BrowserPage, tab: UUID, _ call: BrowserAgentCall
    ) async throws(BrowserAgentFailure) {
        let point = PagePoint(x: located.x, y: located.y)
        page.pointAgent(at: point, presses: true)
        guard try await run(.pressFileInput(uid), on: page) != .bool(true) else { return }
        _ = try await deliver(.click(at: point, button: .primary, count: 1), to: page, tab: tab, call)
    }

    /// Returns once the page asked for files `count` files can answer.
    private func pickerCaught(for id: UUID, takes count: Int, on page: BrowserPage) async throws(BrowserAgentFailure) {
        let deadline = ContinuousClock.now + Self.pickerGrace
        while true {
            let caught: CaughtPicker = try await answer(.caughtFilePicker(for: id), on: page)
            if let refusal = caught.refusal { throw refusal.failure }
            if caught.asked {
                guard count == 1 || caught.multiple else { throw .oneFileOnly }
                return
            }
            guard ContinuousClock.now < deadline else { throw .noFilePicker }
            try? await Task.sleep(for: .milliseconds(100))
        }
    }

    private func give(
        _ files: [BrowserAgentUploadFile], to id: UUID, on page: BrowserPage, tab: UUID, _ call: BrowserAgentCall
    ) async throws(BrowserAgentFailure) {
        for file in files {
            let _: Bool = try await answer(
                .addFile(named: file.name, type: file.type, modified: file.modified, to: id), on: page)
            while let piece = try await file.nextPiece() {
                // The person may have stopped the agent in the tab since.
                _ = try self.page(for: tab, call)
                let _: Bool = try await answer(.addPiece(piece, to: id), on: page)
            }
        }
        let taken: Int = try await answer(.finishUpload(id), on: page)
        guard taken == files.count else { throw .refused("The page did not take the files.") }
    }

    /// What `script` answered in the page's own world. No answer means the
    /// page that was asked is gone.
    private func answer<Answer: Decodable>(_ script: BrowserAgentPageScript, on page: BrowserPage)
        async throws(BrowserAgentFailure) -> Answer
    {
        guard
            let evaluated = await page.enginePage.evaluate(
                script.source, in: .page, timeout: Self.uploadScriptTimeout)
        else {
            throw page.scriptDialog.map(BrowserAgentFailure.dialog) ?? .timedOut
        }
        if let error = evaluated.error { throw .script(error) }
        guard let json = evaluated.json, let answer = try? JSONDecoder().decode(Answer.self, from: Data(json.utf8))
        else { throw .uploadInterrupted }
        return answer
    }
}
