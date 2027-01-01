import Foundation

/// Setup as one window of steps beside a live preview of the browser it
/// builds. The manual setup starts with setup, so every step edits the same
/// Spaces. The chosen browser's import is applied only when the person starts
/// browsing.
extension BrowserOnboardingFlow {
    // MARK: - Variables

    /// The browser chosen to bring tabs from, while one is.
    var chosenSource: BrowserInstalledImportSource? {
        offeredSources.first(where: isSelected)
    }

    /// Whether the chosen browser's Spaces are ready to preview and bring in.
    var hasIncomingSpaces: Bool {
        (review?.includedSpaceCount ?? 0) > 0
    }

    /// The Space the preview opens on once the chosen browser's Spaces are
    /// read: the first one it brings.
    var firstIncomingPreviewSpaceID: UUID? {
        review?.spaces.first(where: \.included).map { $0.destinationID ?? $0.source.id }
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
        if move.importsFirst {
            commitReviewedImport(onCompleted: finish)
        } else {
            finish()
        }
    }
}
