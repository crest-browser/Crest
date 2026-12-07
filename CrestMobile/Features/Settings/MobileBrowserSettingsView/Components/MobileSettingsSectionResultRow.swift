import SwiftUI

/// A section a Settings search found, indented under the row of the page
/// it's on. Choosing it opens the page at the section.
struct MobileSettingsSectionResultRow: View {
    /// Lines the section up with the title of the page row above it.
    private static let indent: CGFloat = 44

    let result: SettingsSearchEntry
    let destination: BrowserSettingsDestination

    var body: some View {
        HStack(spacing: CrestSpacing.extraSmall) {
            Text(result.title)
            // A section drawn twice on one page names the part that folds.
            if result.target.destination.foldsIntoParent {
                Text(result.target.destination.navigationTitle).foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        .padding(.leading, Self.indent)
        .padding(.vertical, CrestSpacing.extraExtraSmall)
        // The whole row takes the tap, not only its text.
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        // VoiceOver says where the result goes as well as what it is.
        .accessibilityLabel(Text("\(Text(result.title)), \(Text(destination.navigationTitle))"))
    }
}
