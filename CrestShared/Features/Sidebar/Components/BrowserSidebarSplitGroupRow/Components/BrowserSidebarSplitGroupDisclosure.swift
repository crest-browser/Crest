import SwiftUI

/// The split's disclosure in an opened split's symbol column. A pointer
/// sidebar shows the stacked icons, and a chevron in their place while the
/// pointer is over them, pointing down while the split is open. A touch
/// sidebar shows a chevron in their place while the split is collapsed.
struct BrowserSidebarSplitGroupDisclosure: View {
    // MARK: - Variables

    let configuration: BrowserSidebarSplitGroupRowConfiguration
    /// The chevron's point size.
    let glyphSize: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

    var body: some View {
        if configuration.capabilities.showsSplitsInOneRow {
            ZStack {
                BrowserSidebarSplitGroupIcon(configuration: configuration)
                    .opacity(isHovering ? 0 : 1)
                Image(systemName: "chevron.right")
                    .font(.system(size: glyphSize, weight: .bold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(!configuration.isCompact && !reduceMotion ? 90 : 0))
                    .flipsForRightToLeftLayoutDirection(true)
                    .opacity(isHovering ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(.rect)
            .modifier(BrowserPlatformRowHoverModifier(isHovering: $isHovering))
            .animation(CrestMotion.disclosure.unlessReducingMotion(reduceMotion), value: isHovering)
            .animation(CrestMotion.disclosure.unlessReducingMotion(reduceMotion), value: configuration.isCompact)
        } else {
            CrestDisclosureIcon(isCollapsed: configuration.isCollapsed, glyphSize: glyphSize) {
                BrowserSidebarSplitGroupIcon(configuration: configuration)
            }
        }
    }
}

/// The split's stacked icons: its tabs' favicons as a small deck, the tab
/// the window shows in front, or the emoji the person chose.
struct BrowserSidebarSplitGroupIcon: View {
    let configuration: BrowserSidebarSplitGroupRowConfiguration

    private var tabScale: Double { BrowserDeviceAppearanceStore.shared.tabScale }

    /// How large each card of the stack draws: a member favicon's size, at
    /// the sidebar's density.
    private var glyphSize: CGFloat {
        configuration.metrics.headerGlyphSize * BrowserSidebarDensity(tabScale).contentScale
    }

    var body: some View {
        Group {
            if let emoji = configuration.emojiIcon {
                Text(emoji)
                    .font(.system(size: glyphSize))
            } else {
                faviconStack
            }
        }
        .frame(
            width: glyphSize * 1.45,
            height: glyphSize
        )
        .accessibilityHidden(true)
    }

    private var faviconStack: some View {
        BrowserSplitDeck(
            members: BrowserSplitDeck.members(
                configuration.members, of: configuration.groupID,
                cards: configuration.context.window.cards(in: configuration.spaceID)),
            focusedID: configuration.focusedMemberID,
            favicons: configuration.context.favicons,
            profileID: configuration.profileID,
            glyphSize: glyphSize)
    }
}
