import SwiftUI

/// The welcome, filling setup's window as Crest's website opens: Crest's
/// mark, the steps ahead as colored chips, a greeting, a line on what setup
/// does, and the way in. Nothing else shows while it does, so the way in is
/// the one thing to do.
struct BrowserSetupLanding<Leading: View, Forward: View>: View {
    // MARK: - Variables

    let chips: BrowserSetupStepChips
    let greeting: LocalizedStringResource?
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
        self.init(
            chips: BrowserSetupStepChips(chips: walk.chips, size: .welcome, open: open),
            greeting: walk.opening.greeting, welcome: welcome, leading: leading(), forward: forward())
    }

    private init(
        chips: BrowserSetupStepChips, greeting: LocalizedStringResource?, welcome: BrowserOnboardingWelcomeAction,
        leading: Leading, forward: Forward
    ) {
        self.chips = chips
        self.greeting = greeting
        self.welcome = welcome
        self.leading = leading
        self.forward = forward
    }

    // MARK: - Actions - Drawing

    var body: some View {
        VStack(spacing: BrowserSetupLandingMetrics.spacing) {
            CrestStartPageMark()
                .frame(width: BrowserSetupLandingMetrics.markSize, height: BrowserSetupLandingMetrics.markSize)
                .accessibilityHidden(true)
            chips
            Text("Welcome to Crest")
                .font(CrestTypography.display(BrowserSetupLandingMetrics.titleSize))
                .tracking(BrowserSetupLandingMetrics.titleTracking)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Group {
                if welcome.opensCrest {
                    Text("Your Spaces came in from iCloud, ready to use.")
                } else if let greeting {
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

#if os(iOS)
    extension BrowserSetupLanding {
        // MARK: - Initializers

        init(
            steps: [BrowserSetupStep], welcome: BrowserOnboardingWelcomeAction,
            open: ((BrowserSetupStep) -> Void)? = nil, @ViewBuilder leading: () -> Leading,
            @ViewBuilder forward: () -> Forward
        ) {
            self.init(
                chips: BrowserSetupStepChips(steps: steps, current: nil, size: .welcome, open: open),
                greeting: SetupWalkStep.bring.greeting, welcome: welcome, leading: leading(), forward: forward())
        }
    }
#endif

enum BrowserSetupLandingMetrics {
    static let spacing: CGFloat = 26
    static let markSize: CGFloat = 76
    static let titleSize: CGFloat = 84
    /// Display type set tight, as Crest's headlines are.
    static let titleTracking: CGFloat = -1
    static let bodyWidth: CGFloat = 560
    static let inset: CGFloat = 48
}
