import SwiftUI

/// The Library button: opens the shown Space's Library on all it keeps, or
/// closes it, as the Mac's does. Beside the page the Library takes the
/// sidebar's place; where the sidebar is the screen it comes up as a sheet.
///
/// A badge counts downloads nobody has looked at, ringed while any runs, and
/// stays up with a download's arrow while one runs that has been seen. The
/// button bounces as a download lands. Held, it lists the Library's views, as
/// the core lays them out for the device, the way a bar's back button lists
/// history: a menu with a primary action, since a bar item would turn a context menu into the menu a tap opens. All leads
/// the list, so a bar that folds the button into its overflow menu, where
/// only the list is left, still opens the Library on everything.
struct MobileSpaceLibraryButton: View {
    // MARK: - Variables

    let browser: BrowserStore
    let isOpen: Bool
    let badge: DownloadBadgeState?
    let accent: Color
    let toggle: () -> Void
    /// Reports where the button lies, so a finished download flies to it.
    let recordFrame: (CGRect) -> Void
    /// The rows the menu ends with where the button is a piece of the window's
    /// own layout, or nil.
    var ending: MobileLayoutMenuEnding?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Menu {
            Group {
                if let space = browser.shownSpace {
                    BrowserLibraryMenuRows(browser: browser, assignment: BrowserSpaceRuntimeAssignment(space: space))
                }
                if let ending { ending } else { MobileWindowCustomizeMenuRow() }
            }
            .crestMenuActionLabelStyle()
        } label: {
            // On the label alone, so the menu's own symbols stay outlined.
            MobileSpaceUtilityButtonLabel(title: "Library", systemImage: "books.vertical")
                .symbolVariant(isOpen ? .fill : .none)
        } primaryAction: {
            toggle()
        }
        .menuStyle(.button)
        .foregroundStyle(.primary)
        .symbolEffect(.bounce, value: reduceMotion ? nil : badge?.newestUnacknowledgedID)
        .modifier(
            MobileSpaceUtilityBadge(
                count: badge?.newCount ?? 0,
                tint: badge?.usesDangerTint == true ? CrestColor.danger : accent,
                progress: badge?.progress,
                isTransferring: badge?.isTransferring == true
            )
        )
        .accessibilityLabel(Text(BrowserUtilitySurface.library.title))
        .accessibilityValue(accessibilityValue)
        .accessibilityIdentifier("library-button")
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            recordFrame(frame)
        }
    }

    private var accessibilityValue: String {
        let state = isOpen ? String(localized: "Open") : String(localized: "Closed")
        guard let badge, badge.newCount > 0 else { return state }
        return String(localized: "\(state), \(badge.newCount) new downloads")
    }
}

#if DEBUG
    #Preview("Download badge") {
        @Previewable @State var isOpen = false
        let badges = BrowserUtilityListPreviewFixture.downloadBadges
        HStack(spacing: CrestSpacing.large) {
            ForEach(badges.indices, id: \.self) { index in
                MobileSpaceLibraryButton(
                    browser: .preview(), isOpen: isOpen, badge: badges[index],
                    accent: SpaceBranding.fallbackColor.color,
                    toggle: { isOpen.toggle() }, recordFrame: { _ in }
                )
            }
        }
        .padding()
    }
#endif
