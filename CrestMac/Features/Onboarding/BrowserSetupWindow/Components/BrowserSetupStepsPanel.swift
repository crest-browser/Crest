import SwiftUI

/// Setup's sheet of paper: the welcome, filling the window, then each step in
/// turn on a third of it, with the steps as colored chips along the top, the
/// one open now named, and along the bottom Back to the page before and the
/// way on: to the next step, or into Crest.
struct BrowserSetupStepsPanel: View {
    // MARK: - Variables

    let flow: BrowserOnboardingFlow
    let state: SetupFlowState
    /// How wide the steps lie once the welcome gives way to them.
    let stepsWidth: CGFloat
    let welcome: BrowserOnboardingWelcomeAction
    @Binding var shownSpaceID: UUID?
    let close: () -> Void
    let startBrowsing: (SetupFinishMove) -> Void
    let openCrest: () -> Void
    let setUpWithoutCloud: () -> Void

    @State private var failed = false

    private var isLanding: Bool { state.place == .setupWelcomePlace(SetupWelcomePlace()) }

    /// Whether the welcome waits on iCloud and offers no way past it yet.
    private var isCheckingCloud: Bool {
        isLanding && welcome.waitsOnCloud && !welcome.offersSetupWithoutCloud
    }

    private var welcomeOpener: ((SetupWalkChip) -> Void)? {
        guard !isCheckingCloud else { return nil }
        return openStep
    }

    // MARK: - Actions - Drawing

    var body: some View {
        ZStack(alignment: .topLeading) {
            if isLanding {
                landing
                    .transition(.opacity)
            } else {
                steps
                    .frame(width: stepsWidth)
                    .frame(maxHeight: .infinity)
                    .transition(.opacity)
            }
        }
        .disabled(flow.isCompletingSetup || flow.isCommittingImport)
    }

    /// The welcome: the steps ahead, a greeting, and the way in.
    private var landing: some View {
        BrowserSetupLanding(walk: state.walk, welcome: welcome, open: welcomeOpener) {
            if let leading = state.walk.leading {
                BrowserSetupWalkButton(offered: leading) { press(leading) }
                    .buttonStyle(.crestSecondary)
            } else if welcome.opensCrest {
                Button("Start Browsing", action: openCrest)
                    .buttonStyle(.crestSecondary)
                    .help("Start Crest with your Spaces from iCloud, without setting it up")
                    .accessibilityIdentifier(BrowserSetupAccessibilityID.openCrest)
            }
        } forward: {
            HStack(spacing: CrestSpacing.medium) {
                if isCheckingCloud {
                    ProgressView().controlSize(.small)
                }
                forward
                    .buttonStyle(.crestPrimary)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    /// The step open now, its page, and the way on.
    private var steps: some View {
        let pages = BrowserSetupPages(flow: flow, shownSpaceID: $shownSpaceID, openSpace: openSpace)
        return VStack(spacing: 0) {
            header
            Group {
                if !failed, let assets = BrowserInternalPage.assets, let session = pages.session(for: state) {
                    BrowserInternalPage(assets: assets, page: session, failed: $failed)
                } else {
                    BrowserSetupPageStack(place: state.place, cameBack: state.cameBack) { place in
                        place?.drawn(by: pages)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            footer
        }
    }

    private var header: some View {
        BrowserSetupStepChips(chips: state.walk.chips, size: .compact, open: openStep)
            .padding(.horizontal, BrowserSetupStepsPanelMetrics.headerInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: BrowserSetupStepsPanelMetrics.headerHeight)
            .padding(.top, BrowserSetupStepsPanelMetrics.headerTop)
    }

    /// Back on the leading side, and the way on at the trailing side.
    private var footer: some View {
        HStack(spacing: CrestSpacing.medium) {
            if let leading = state.walk.leading {
                BrowserSetupWalkButton(offered: leading) { press(leading) }
                    .buttonStyle(.crestSecondary)
            }
            if flow.isCommittingImport || flow.isCompletingSetup {
                ProgressView().controlSize(.small)
            }
            Spacer()
            forward
                .buttonStyle(.crestPrimary)
                .keyboardShortcut(.defaultAction)
        }
        .padding(BrowserSetupStepsPanelMetrics.footerInset)
    }

    private var forward: some View {
        let offered = state.walk.forward
        return BrowserSetupWalkButton(offered: offered) {
            guard !isCheckingCloud else { return }
            leaveCloudWait()
            press(offered)
            showEditedSpace()
        }
        .disabled(isCheckingCloud || (offered.button == .startBrowsing && flow.isReading))
    }

    // MARK: - Actions - Walking

    private func press(_ offered: SetupOfferedButton) {
        guard offered.isEnabled else { return }
        offered.move.perform(on: self)
    }

    private func openStep(_ chip: SetupWalkChip) {
        guard !isCheckingCloud, chip.open.place != state.place else { return }
        leaveCloudWait()
        flow.show(chip.open.place)
        showEditedSpace()
    }

    private func openSpace(_ spaceID: UUID) {
        flow.show(.setupSpacePlace(SetupSpacePlace(spaceID: spaceID)))
        showEditedSpace()
    }

    private func leaveCloudWait() {
        if isLanding && welcome.waitsOnCloud { setUpWithoutCloud() }
    }

    /// Opening an editor brings its Space into view. Back keeps the preview's selection.
    private func showEditedSpace() {
        if let spaceID = flow.state?.walk.editedSpaceID { shownSpaceID = spaceID }
    }
}

extension BrowserSetupStepsPanel: SetupMovePerformer {
    // MARK: - Actions - Performing moves

    func setupGoMove(_ value: SetupGoMove) {
        flow.show(value.show.place)
    }

    func setupFinishMove(_ value: SetupFinishMove) {
        startBrowsing(value)
    }

    func setupLeaveMove(_ value: SetupLeaveMove) {
        close()
    }
}

enum BrowserSetupStepsPanelMetrics {
    static let headerHeight: CGFloat = 40
    /// The chips sit below the window's buttons, which lie over the sheet.
    static let headerTop: CGFloat = 40
    static let headerInset: CGFloat = 30
    static let footerInset = EdgeInsets(top: 12, leading: 30, bottom: 26, trailing: 30)
}
