import SwiftUI

/// What a launch shows while its library is still opening. A large library
/// takes a moment at every launch, which the spinner alone stands for; the
/// words come only when it takes as long as it does when an update moves it
/// into new files.
struct BrowserLibraryPreparationView: View {
    // MARK: - Static Variables

    /// How long the spinner shows before the words join it.
    private static let patience: Duration = .seconds(3)

    // MARK: - Variables

    @State private var saysWhy = false

    // MARK: - Body

    var body: some View {
        VStack(spacing: CrestSpacing.large) {
            ProgressView()
            Text("Preparing your library…")
                .font(.headline)
                .opacity(saysWhy ? 1 : 0)
                .accessibilityHidden(!saysWhy)
        }
        .padding(CrestSpacing.section)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("library-preparation")
        .task {
            guard (try? await Task.sleep(for: Self.patience)) != nil else { return }
            saysWhy = true
        }
    }
}
