import SwiftUI

/// A timeline section's running head: its name in Crest's display face, and
/// its date beside it in small caps.
struct BrowserUtilityRunningHead: View {
    let timeframe: BrowserUtilityTimeSection
    /// How far the head stands in: in line with the rows' icons, or with
    /// the tiles' pictures.
    var leadingInset = BrowserUtilityListMetrics.contentInset

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CrestSpacing.small) {
            Text(timeframe.title)
                .font(CrestTypography.sectionHeading)
                .foregroundStyle(.primary)
            // The list lies on the Space's colors, where only its own ink
            // reads on every one of them.
            Text(timeframe.caption)
                .crestCapsLabel(.secondary)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        // In line with what it heads, with a day's room above it.
        .padding(.horizontal, leadingInset)
        .padding(.top, CrestSpacing.medium)
        .padding(.bottom, CrestSpacing.extraExtraSmall)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
