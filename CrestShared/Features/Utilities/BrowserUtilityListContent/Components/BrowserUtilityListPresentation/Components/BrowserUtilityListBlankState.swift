import SwiftUI

/// What a utility list shows while its rows are being prepared: nothing,
/// unless preparing takes long enough to notice, and then a small spinner,
/// where the shell lays no loading cover of its own over the list.
struct BrowserUtilityListBlankState: View {
    // MARK: - Static Variables

    /// How long preparing runs before the spinner shows, so a list that is
    /// ready at once never flashes it.
    private static let progressDelay = Duration.milliseconds(600)

    // MARK: - Variables

    let dismiss: (() -> Void)?

    @Environment(\.browserUtilityListLoadingIsCovered) private var loadingIsCovered
    @State private var showsProgress = false

    var body: some View {
        ZStack {
            Color.clear
                .contentShape(.rect)
                .onTapGesture {
                    dismiss?()
                }
                .accessibilityHidden(true)

            if showsProgress, !loadingIsCovered {
                ProgressView("Loading…")
                    .controlSize(.small)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            try? await Task.sleep(for: Self.progressDelay)
            guard !Task.isCancelled else { return }
            withAnimation(CrestMotion.contentState) { showsProgress = true }
        }
    }
}
