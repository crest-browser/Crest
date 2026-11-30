import SwiftUI

/// The welcome, filling setup's window as Crest's website opens: Crest's
/// mark, the steps ahead as colored chips, a greeting, a line on what setup
/// does, and the way in. Nothing else shows while it does, so the way in is
/// the one thing to do.
struct BrowserSetupLanding<Leading: View, Forward: View>: View {
    // MARK: - Variables

    let walk: SetupWalk
    let open: ((SetupWalkChip) -> Void)?
    let welcome: BrowserOnboardingWelcomeAction
    /// What the welcome offers beside the way in, if anything.
    let leading: Leading
    /// The way in.
    let forward: Forward

    // MARK: - Initializers

    init(
        walk: SetupWalk, welcome: BrowserOnboardingWelcomeAction,
        open: ((SetupWalkChip) -> Void)? = nil, @ViewBuilder leading: () -> Leading,
        @ViewBuilder forward: () -> Forward
    ) {
        self.walk = walk
        self.open = open
        self.welcome = welcome
        self.leading = leading()
        self.forward = forward()
    }

    // MARK: - Actions - Drawing

    var body: some View {
        VStack(spacing: BrowserSetupLandingMetrics.spacing) {
            CrestStartPageMark()
                .frame(width: BrowserSetupLandingMetrics.markSize, height: BrowserSetupLandingMetrics.markSize)
                .accessibilityHidden(true)
            BrowserSetupStepChips(chips: walk.chips, size: .welcome, open: open)
            Text("Welcome to Crest")
                .font(CrestTypography.display(BrowserSetupLandingMetrics.titleSize))
                .tracking(BrowserSetupLandingMetrics.titleTracking)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Group {
                if welcome.opensCrest {
                    Text("Your Spaces came in from iCloud, ready to use.")
                } else if let greeting = walk.opening.greeting {
                    Text(greeting)
                }
            }
            .font(CrestTypography.lead)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: BrowserSetupLandingMetrics.bodyWidth)
            HStack(spacing: CrestSpacing.medium) {
                leading
                forward
            }
            .controlSize(.extraLarge)
            .padding(.top, CrestSpacing.small)
        }
        .padding(BrowserSetupLandingMetrics.inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

enum BrowserSetupLandingMetrics {
    static let spacing: CGFloat = 26
    static let markSize: CGFloat = 76
    static let titleSize: CGFloat = 84
    /// Display type set tight, as Crest's headlines are.
    static let titleTracking: CGFloat = -1
    static let bodyWidth: CGFloat = 560
    static let inset: CGFloat = 48
}
