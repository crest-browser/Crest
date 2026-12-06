import SwiftUI

/// The row under the Library's search that picks what it lists: everything
/// on one timeline, or one of its lists on its own. It is drawn as the Space
/// picker is, in the same well with the same concentric corners, which follow
/// the person's corner setting, and the chosen view lies on what their
/// selected tab style draws. A sidebar too narrow for the names shows their
/// symbols.
struct SpaceSidebarLibraryViewPicker: View {
    // MARK: - Variables

    let surface: BrowserUtilitySurface
    let choose: (BrowserUtilitySurface) -> Void

    @Environment(\.colorScheme) private var colorScheme

    /// The Space picker's compact track, as tall as the address field.
    private var style: CrestSpaceIconPickerStyle {
        CrestSpaceIconPickerStyle.compact.rounded(CGFloat(BrowserDeviceAppearanceStore.shared.sidebarCornerRadius))
    }

    var body: some View {
        let style = style
        ViewThatFits(in: .horizontal) {
            track(showsTitles: true, style: style)
            track(showsTitles: false, style: style)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Library")
    }

    // MARK: - Actions - Drawing

    private func track(showsTitles: Bool, style: CrestSpaceIconPickerStyle) -> some View {
        SpaceSidebarLibraryViewSegments {
            ForEach(BrowserUtilitySurface.libraryViews) { view in
                segment(view, showsTitle: showsTitles, style: style)
            }
        }
        .padding(style.trackPadding)
        .background {
            CrestSpaceIconPickerShape(style: style)
                .fill(CrestSpaceIconPickerTone.over(colorScheme).wellColor)
        }
    }

    private func segment(
        _ view: BrowserUtilitySurface, showsTitle: Bool, style: CrestSpaceIconPickerStyle
    ) -> some View {
        let isSelected = view == surface
        return Button {
            choose(view)
        } label: {
            Group {
                if showsTitle {
                    Text(title(of: view))
                } else {
                    Image(systemName: view.systemImage)
                        .accessibilityLabel(Text(title(of: view)))
                }
            }
            .font(.callout)
            .fontWeight(isSelected ? .semibold : .regular)
            .lineLimit(1)
            .foregroundStyle(isSelected ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .padding(.horizontal, CrestSpacing.small)
            .frame(maxWidth: .infinity)
            .frame(height: style.segmentHeight)
        }
        .buttonStyle(
            SpaceSidebarLibraryViewSegmentStyle(
                isSelected: isSelected, cornerRadius: style.cornerRadius(forHeight: style.segmentHeight))
        )
        .help(Text(title(of: view)))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("library-view-\(view.name)")
    }

    /// The Library itself reads "All" here, beside its lists, as the core
    /// names it.
    private func title(of view: BrowserUtilitySurface) -> LocalizedStringResource {
        view.libraryViewTitle
    }
}

/// Lays the picker's segments side by side across its width, each as wide as
/// what it shows and an equal share of the room left over, so the symbols
/// share the width equally as the Space picker's crests do. It asks for room
/// for every name in full, so the picker falls back to symbols before a name
/// is cut.
private struct SpaceSidebarLibraryViewSegments: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return CGSize(
            width: proposal.width ?? sizes.map(\.width).reduce(0, +), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = subviews.map { $0.sizeThatFits(.unspecified).width }
        let total = widths.reduce(0, +)
        let share = (bounds.width - total) / CGFloat(max(subviews.count, 1))
        var x = bounds.minX
        for (subview, width) in zip(subviews, widths) {
            let placed = max(0, width + share)
            subview.place(
                at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading,
                proposal: ProposedViewSize(width: placed, height: bounds.height))
            x += placed
        }
    }
}

/// A segment of the Library's picker, drawn as a tab of the sidebar is in the
/// segment's own corners: under the pointer it takes the tab's hover, and
/// chosen, it lies on what the person's selected tab style draws, with its
/// text in that style's ink.
private struct SpaceSidebarLibraryViewSegmentStyle: ButtonStyle {
    let isSelected: Bool
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        SpaceSidebarLibraryViewSegment(
            label: configuration.label, isSelected: isSelected, isPressed: configuration.isPressed,
            cornerRadius: cornerRadius)
    }
}

private struct SpaceSidebarLibraryViewSegment<Label: View>: View {
    let label: Label
    let isSelected: Bool
    let isPressed: Bool
    let cornerRadius: CGFloat

    @Environment(\.sidebarSpacePresentation) private var presentation
    @State private var isHovering = false

    var body: some View {
        label
            .contentShape(.rect)
            .modifier(
                BrowserTabAppearanceSurface(
                    appearance: BrowserDeviceAppearanceStore.shared.tabs,
                    accent: accent,
                    isPinned: false,
                    isSelected: isSelected,
                    isHovering: isHovering || isPressed,
                    cornerRadius: cornerRadius
                )
            )
            .modifier(BrowserSelectedTabRowAppearance(isSelected: isSelected))
            .onHover { isHovering = $0 }
    }

    /// The accent the Space's tabs wear.
    private var accent: Color {
        (BrowserDeviceAppearanceStore.shared.tabs.color ?? presentation?.branding.primaryColor
            ?? SpaceBranding.fallbackColor).color
    }
}
