import SwiftUI

/// A settings section's title, in the platform's section-header place and
/// Crest's rounded heavy type.
struct CrestSettingsSectionHeading: View {
    let title: Text

    init(title: LocalizedStringKey) {
        self.title = Text(title)
    }

    init(_ title: Text) {
        self.title = title
    }

    var body: some View {
        title
            .font(CrestTypography.sectionHeading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}
