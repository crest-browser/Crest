import SwiftUI

/// The Library button in the Space switcher's corner at the window's edge:
/// opens the shown Space's Library in the sidebar, or closes it.
///
/// A ring around it shows running downloads' progress, a badge counts
/// finished downloads nobody has looked at, and it bounces as a download
/// lands in it. Its menu opens one of the Library's lists on its own.
struct BrowserSidebarLibraryButton: View {
    // MARK: - Static Variables

    /// The width of the ring that shows the running downloads' progress
    /// around the button.
    private static let progressLineWidth: CGFloat = 2

    // MARK: - Variables

    let isOpen: Bool
    let downloads: [DownloadState]
    let newDownloads: [DownloadState]
    let badgeColor: Color
    let toggle: () -> Void
    /// Opens the Library on one of its lists.
    let open: (BrowserUtilitySurface) -> Void
    /// Reports where the button lies, so a finished download flies to it.
    let recordFrame: (CGRect) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(BrowserMacDownloadFeedbackState.self) private var downloadFeedback: BrowserMacDownloadFeedbackState?

    // MARK: - Initializers

    init(
        isOpen: Bool, downloads: [DownloadState], newDownloads: [DownloadState], badgeColor: Color,
        toggle: @escaping () -> Void, open: @escaping (BrowserUtilitySurface) -> Void,
        recordFrame: @escaping (CGRect) -> Void
    ) {
        self.isOpen = isOpen
        self.downloads = downloads
        self.newDownloads = newDownloads
        self.badgeColor = badgeColor
        self.toggle = toggle
        self.open = open
        self.recordFrame = recordFrame
    }

    /// The Library button of the window `context` stands for, for its shown
    /// Space.
    init(context: BrowserSidebarContext) {
        let space = context.browser.shownSpace
        let downloadCenter = context.pageAccess.downloadCenter
        self.init(
            isOpen: context.utilityPresentation.surface != nil,
            downloads: space.map { downloadCenter.items(for: $0.profileID) } ?? [],
            newDownloads: space.map { downloadCenter.unacknowledgedItems(for: $0.profileID) } ?? [],
            badgeColor: space?.settings.look.primaryColor.color ?? CrestBrandTheme.accent,
            toggle: context.utilityPresentation.toggleLibrary,
            open: context.utilityPresentation.present,
            recordFrame: context.utilityPresentation.recordTriggerFrame
        )
    }

    // MARK: - Actions - Drawing

    var body: some View {
        Button(String(localized: BrowserUtilitySurface.library.title), systemImage: "books.vertical", action: toggle)
            .symbolVariant(isOpen ? .fill : .none)
            .background {
                if isDownloading {
                    BrowserDownloadProgressRing(
                        fraction: downloads.notificationProgress, tint: badgeColor,
                        lineWidth: Self.progressLineWidth
                    )
                    .transition(.opacity)
                }
            }
            .animation(CrestMotion.contentState.unlessReducingMotion(reduceMotion), value: isDownloading)
            .contextMenu {
                Group {
                    ForEach(BrowserUtilitySurface.all) { surface in
                        Button(String(localized: surface.title), systemImage: surface.systemImage) {
                            open(surface)
                        }
                    }
                }
                .crestMenuActionLabelStyle()
            }
            .symbolEffect(.bounce, value: reduceMotion ? nil : downloadFeedback?.arrivalCount)
            .overlay(alignment: .topTrailing) {
                if !newDownloads.isEmpty {
                    BrowserUtilityNotificationBadge(
                        count: newDownloads.count,
                        tint: downloads.badgeTint(otherwise: badgeColor),
                        // The ring around the button carries the progress.
                        progress: nil
                    )
                    .offset(
                        x: BrowserUtilitySwitcherLayout.notificationBadgeOffset,
                        y: -BrowserUtilitySwitcherLayout.notificationBadgeOffset
                    )
                    .allowsHitTesting(false)
                }
            }
            .help(Text(BrowserUtilitySurface.library.title))
            .accessibilityValue(accessibilityValue)
            .accessibilityIdentifier("library-button")
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                recordFrame(frame)
            }
    }

    /// Whether a download is moving bytes, which rings the button.
    private var isDownloading: Bool {
        downloads.contains { $0.phase.isTransferring }
    }

    private var accessibilityValue: String {
        let state = isOpen ? String(localized: "Open") : String(localized: "Closed")
        guard !newDownloads.isEmpty else { return state }
        return String(localized: "\(state), \(newDownloads.count) new downloads")
    }
}
