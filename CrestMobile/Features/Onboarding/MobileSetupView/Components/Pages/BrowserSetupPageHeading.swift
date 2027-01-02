import SwiftUI

/// A setup page’s name over its first section.
struct BrowserSetupPageHeading: View {
    // MARK: - Variables

    let title: Text

    // MARK: - Initializers

    init(_ title: LocalizedStringResource) {
        self.title = Text(title)
    }

    init(verbatim title: String) {
        self.title = Text(verbatim: title)
    }

    // MARK: - Actions - Drawing

    var body: some View {
        title
            .font(CrestTypography.display(22, relativeTo: .title2))
            .foregroundStyle(Color.primary)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}
