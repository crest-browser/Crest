import SwiftUI

struct BrowserUtilityFanDestinationButton: View {
    let surface: BrowserUtilitySurface
    let selectedSurface: BrowserUtilitySurface?
    let badgeColor: Color
    let downloads: [DownloadState]
    let newDownloadCount: Int
    let select: (BrowserUtilitySurface) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        styledButton
            .overlay(alignment: .topTrailing) {
                if surface == .downloads, newDownloadCount > 0 {
                    BrowserUtilityNotificationBadge(
                        count: newDownloadCount,
                        tint: downloads.badgeTint(otherwise: badgeColor),
                        progress: downloads.notificationProgress
                    )
                    .offset(
                        x: BrowserUtilitySwitcherLayout.notificationBadgeOffset,
                        y: -BrowserUtilitySwitcherLayout.notificationBadgeOffset
                    )
                }
            }
            .zIndex(surface == .downloads ? 1 : 0)
            .help(Text(surface.title))
            .accessibilityLabel(Text(surface.title))
            .accessibilityValue(Text(accessibilityValue))
            .accessibilityAddTraits(selectedSurface == surface ? .isSelected : [])
            .accessibilityIdentifier(BrowserUtilityAccessibilityID.destination(surface))
    }

    private var destinationButton: some View {
        Button {
            select(surface)
        } label: {
            Image(systemName: symbol)
                .symbolVariant(selectedSurface == surface ? .fill : .none)
                .symbolEffect(
                    .bounce,
                    value: reduceMotion ? 0 : newDownloadCount
                )
        }
        .labelStyle(.iconOnly)
    }

    /// Each destination stands on the device's material, as the pins do, and
    /// the one shown lies on paper, as the sidebar's selected tab does.
    private var styledButton: some View {
        destinationButton
            .buttonStyle(
                CrestChromeButtonStyle(
                    controlSize: CGSize(
                        width: BrowserUtilitySwitcherLayout.buttonSize,
                        height: BrowserUtilitySwitcherLayout.buttonSize),
                    cornerRadius: BrowserUtilitySwitcherLayout.buttonSize / 2, restsOnMaterial: true,
                    isSelected: selectedSurface == surface, selectsOnPaper: true)
            )
    }

    private var symbol: String {
        guard surface == .downloads else { return surface.systemImage }
        if downloads.contains(where: { $0.phase.needsAttention }) {
            return "exclamationmark.arrow.trianglehead.2.clockwise.rotate.90"
        }
        if downloads.contains(where: { $0.phase.isLive }) {
            return "arrow.down.circle"
        }
        return "arrow.down.circle.fill"
    }

    private var accessibilityValue: LocalizedStringResource {
        if selectedSurface == surface {
            return BrowserUtilityPresentation.selected
        }
        guard surface == .downloads else {
            return BrowserUtilityPresentation.notSelected
        }
        return BrowserUtilityPresentation.downloadCount(downloads.count)
    }
}

/// A count of new things at a button's corner, in the badge colour. While
/// downloads run it wears their progress as a ring round itself
/// (``BrowserDownloadProgressRing``), and with nothing new to count it shows
/// the arrow of a download on its way.
struct BrowserUtilityNotificationBadge: View {
    // MARK: - Static Variables

    /// The width of the ring that shows the running downloads' progress.
    private static let progressLineWidth: CGFloat = 1.5
    /// The room between the badge and its ring.
    private static let progressGap: CGFloat = 1.5
    /// How far the ring stands out past the badge.
    static let ringReach = progressGap + progressLineWidth

    // MARK: - Variables

    let count: Int
    let tint: Color
    /// The running downloads' finished fraction, or nil while it cannot be
    /// known or none runs.
    let progress: Double?
    /// Whether downloads are running, which rings the badge even while their
    /// size cannot be known.
    var isTransferring = false

    // MARK: - Actions - Drawing

    var body: some View {
        label
            .font(.caption2.weight(.bold))
            .monospacedDigit()
            .browserReadableForeground(over: tint)
            .padding(.horizontal, CrestSpacing.extraSmall)
            .frame(
                minWidth: BrowserUtilitySwitcherLayout.notificationBadgeMinimumSize,
                minHeight: BrowserUtilitySwitcherLayout.notificationBadgeMinimumSize
            )
            .background(tint, in: .capsule)
            .background {
                if isTransferring || progress != nil {
                    // Round the badge, outside the frame it is placed by.
                    BrowserDownloadProgressRing(fraction: progress, tint: tint, lineWidth: Self.progressLineWidth)
                        .padding(-(Self.progressGap + Self.progressLineWidth))
                        .transition(.opacity)
                }
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var label: some View {
        if count > 0 {
            Text("\(min(count, 99))")
        } else {
            Image(systemName: "arrow.down")
        }
    }
}
