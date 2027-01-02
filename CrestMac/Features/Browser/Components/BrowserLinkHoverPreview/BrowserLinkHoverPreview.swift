import SwiftUI

/// Where a link the pointer rests on leads, at the bottom corner of the page
/// on Crest's flyout surface.
struct BrowserLinkHoverPreview: View {
    // MARK: - Static Variables

    /// The flyout's corner, a step under the control radius to suit its
    /// single line of small text.
    private static let cornerRadius: CGFloat = 10

    // MARK: - Variables

    let hover: BrowserLinkHoverController
    let page: CorePage

    // MARK: - Actions - Presentation

    var body: some View {
        GeometryReader { geometry in
            if let destination = hover.destination {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: destination.text)
                        .foregroundStyle(.primary)
                        .lineLimit(hover.isExpanded ? 4 : 1)
                        .truncationMode(hover.isExpanded ? .tail : .middle)
                        .multilineTextAlignment(.leading)
                        .accessibilityLabel("Link destination")
                        .accessibilityValue(Text(verbatim: destination.text))
                        .accessibilityIdentifier("browser-link-hover-preview")
                    if let outcome = page.clickOutcome(
                        of: destination.text, topLevel: hover.isTopLevel, holding: hover.heldModifiers)
                    {
                        Text(outcome.title)
                            .foregroundStyle(.secondary)
                            .fixedSize()
                    }
                }
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .fixedSize(horizontal: false, vertical: true)
                .crestFloatingFlyoutStyle(in: .rect(cornerRadius: Self.cornerRadius))
                .frame(maxWidth: min(560, max(0, geometry.size.width - 24)), alignment: .leading)
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        .allowsHitTesting(false)
    }
}
