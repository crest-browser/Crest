import SwiftUI

struct BrowserDeveloperCaptureFeedbackView: View {
    let feedback: BrowserDeveloperCaptureFeedback

    var body: some View {
        Label(String(localized: feedback.message), systemImage: "checkmark.circle.fill")
            .font(.callout.weight(.semibold))
            .padding(
                .horizontal,
                BrowserWebPageSurfaceMetrics.feedbackHorizontalPadding
            )
            .frame(height: BrowserWebPageSurfaceMetrics.feedbackHeight)
            .background { CrestSurfaceLayer(shape: Capsule()) }
            .crestElevation(.panel)
            .padding(.top, BrowserWebPageSurfaceMetrics.feedbackTopPadding)
            .allowsHitTesting(false)
            .accessibilityAddTraits(.isStaticText)
            .transition(.move(edge: .top).combined(with: .opacity))
    }
}
