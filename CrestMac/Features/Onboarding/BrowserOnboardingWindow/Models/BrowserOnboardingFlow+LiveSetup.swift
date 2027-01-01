import Foundation

/// Setup as one window of steps beside a live preview of the browser it
/// builds. The manual setup starts with setup, so every step edits the same
/// Spaces; one browser at a time comes in as it is, with no review; and the
/// import is applied only when the person starts browsing.
extension BrowserOnboardingFlow {
    // MARK: - Variables

    /// The browser chosen to bring tabs from, while one is.
    var chosenSource: BrowserInstalledImportSource? {
        offeredSources.first(where: isSelected)
    }

    /// Whether the chosen browser's Spaces are ready to preview and bring in.
    var hasIncomingSpaces: Bool {
        review?.hasIncludedSpaces == true
    }

    /// The Space the preview opens on once the chosen browser's Spaces are
    /// read: the first one it brings.
    var firstIncomingPreviewSpaceID: UUID? {
        review?.spaces.first(where: \.included).map { $0.destinationID ?? $0.source.id }
    }

    /// The browser setup would leave: the import of the chosen browser when
    /// there is one, with the manual setup's names and looks on the Spaces it
    /// holds, or else the manual setup applied.
    var setupPreview: BrowserSessionPreview? {
        if hasIncomingSpaces, case .success(let preview) = reviewPreview() {
            return preview.wearing(manualSetup.draft)
        }
        return draftPreview.preview(of: manualSetup, in: browser)
    }

    /// The session setup would leave, as a window of Crest opens over it,
    /// with the images its tabs wear: the chosen browser's import with the
    /// manual setup's names and looks, or else the manual setup applied.
    var setupSession: BrowserSetupSession? {
        if hasIncomingSpaces, case .success(let preview) = reviewPreview() {
            return BrowserSetupSession(seed: preview.seed(wearing: manualSetup.draft), images: preview.images)
        }
        guard let preview = draftPreview.preview(of: manualSetup, in: browser) else { return nil }
        return BrowserSetupSession(seed: preview.seed(wearing: nil), images: preview.images)
    }

    // MARK: - Actions - Live setup

    /// Chooses `source` as the one browser to bring tabs from, reading it at
    /// once, or leaves it out when it is the one chosen.
    func chooseSource(_ source: BrowserInstalledImportSource) {
        guard !isImportSelectionLocked else { return }
        let wasChosen = isSelected(source)
        for other in offeredSources where other.id != source.id && isSelected(other) {
            toggleSelection(other)
        }
        toggleSelection(source)
        guard !wasChosen else { return }
        continueImportQueue()
    }

    /// Reads the chosen browser again after reading it failed, from its own
    /// folder or, when that holds nothing, the folder the person picks.
    func readChosenSourceAgain() {
        guard let source = chosenSource else { return }
        chooseSource(source)
        chooseSource(source)
    }

    /// Starts browsing: applies the chosen browser's import when there is one,
    /// then finishes setup with the manual setup applied, and makes `edits`,
    /// what the person changed in the preview's tabs and folders, in Crest
    /// before it opens.
    func startBrowsing(
        _ move: SetupFinishMove,
        progress: BrowserOnboardingProgressStore,
        spaceAccess: BrowserSpaceAccessController,
        carrying edits: BrowserSetupCopyEdits? = nil,
        onCompleted: @escaping @MainActor () -> Void
    ) {
        guard !isImportSelectionLocked else { return }
        let browser = self.browser
        let finish: @MainActor () -> Void = { [weak self] in
            guard let self else { return }
            completeSetup(progress: progress, spaceAccess: spaceAccess) {
                edits?.replay(into: browser)
                onCompleted()
            }
        }
        guard move.importsFirst else {
            finish()
            return
        }
        afterImport = finish
        commitReviewedImport()
    }
}
