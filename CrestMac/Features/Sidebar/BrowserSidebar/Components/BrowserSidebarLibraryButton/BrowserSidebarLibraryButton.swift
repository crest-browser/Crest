import SwiftUI

/// The Library button in the Space switcher's corner at the window's edge:
/// opens the shown Space's Library in the sidebar, or closes it.
///
/// It bounces as a download lands in it, and its badge rings with running
/// downloads' progress (``BrowserSidebarLibraryCornerLayer``). Its menu opens
/// one of the Library's lists on its own.
///
/// Finished files nobody has looked at pile up in place of its icon, the
/// newest on top, drawn above it with the badge that counts new downloads
/// (``BrowserSidebarLibraryCornerLayer``). The top one is the file itself:
/// clicking it opens it, and dragging it picks it up and hands it to a
/// folder, the page or another app (``BrowserDownloadFilePickUp``).
/// Either takes it off the pile, and opening the Library clears the pile, as
/// the person has seen the files there. Resting the pointer on the button
/// lists the newest downloads up from it (``BrowserSidebarLibraryFlyout``).
struct BrowserSidebarLibraryButton: View {
    // MARK: - Variables

    let isOpen: Bool
    let newDownloads: [DownloadState]
    /// The finished files nobody has looked at, newest first.
    let stacked: [DownloadState]
    /// Whether the button has downloads to list when the pointer rests on it.
    let listsDownloads: Bool
    let toggle: () -> Void
    /// Opens the Library on one of its lists.
    let open: (BrowserUtilitySurface) -> Void
    /// What the hand does with the pile's top file.
    let topHand: BrowserDownloadFilePickUp.Hand
    /// Reports where the button lies, so a finished download flies to it.
    let recordFrame: (CGRect) -> Void
    let flyout: BrowserSidebarLibraryFlyoutPresentation

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The layout editor's picture of the button lists nothing.
    @Environment(\.browserLayoutIsPicture) private var isPicture
    @Environment(BrowserMacDownloadFeedbackState.self) private var downloadFeedback: BrowserMacDownloadFeedbackState?

    // MARK: - Initializers

    init(
        isOpen: Bool, newDownloads: [DownloadState], stacked: [DownloadState], listsDownloads: Bool,
        toggle: @escaping () -> Void,
        open: @escaping (BrowserUtilitySurface) -> Void, topHand: BrowserDownloadFilePickUp.Hand,
        recordFrame: @escaping (CGRect) -> Void, flyout: BrowserSidebarLibraryFlyoutPresentation
    ) {
        self.isOpen = isOpen
        self.newDownloads = newDownloads
        self.stacked = stacked
        self.listsDownloads = listsDownloads
        self.toggle = toggle
        self.open = open
        self.topHand = topHand
        self.recordFrame = recordFrame
        self.flyout = flyout
    }

    /// The Library button of the window `context` stands for, for its shown
    /// Space. A locked Space's files stay hidden behind the plain icon.
    init(context: BrowserSidebarContext, flyout: BrowserSidebarLibraryFlyoutPresentation) {
        let space = context.browser.shownSpace
        let downloadCenter = context.pageAccess.downloadCenter
        let corner = BrowserSidebarLibraryCorner(context: context)
        self.init(
            isOpen: context.utilityPresentation.surface != nil,
            newDownloads: space.map { downloadCenter.unacknowledgedItems(for: $0.profileID) } ?? [],
            stacked: corner.stacked,
            listsDownloads: !corner.listed.isEmpty,
            toggle: context.utilityPresentation.toggleLibrary,
            open: context.utilityPresentation.present,
            topHand: corner.stacked.first.map { corner.hand(for: $0, presentation: flyout) }
                ?? BrowserDownloadFilePickUp.Hand(),
            recordFrame: context.utilityPresentation.recordTriggerFrame,
            flyout: flyout
        )
    }

    // MARK: - Actions - Drawing

    var body: some View {
        face
            .animation(CrestMotion.collection.unlessReducingMotion(reduceMotion), value: stacked.isEmpty)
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
            .accessibilityValue(accessibilityValue)
            .accessibilityIdentifier("library-button")
            .onHover { flyout.pointerOnButton($0 && !isPicture, hasDownloads: listsDownloads) }
            .anchorPreference(key: BrowserSidebarLibraryFlyout.CornerAnchor.self, value: .bounds) { $0 }
            .onGeometryChange(for: CGRect.self) { proxy in
                proxy.frame(in: .global)
            } action: { frame in
                // A finished download flies to the real button, never to a
                // picture of it.
                if !isPicture { recordFrame(frame) }
            }
    }

    /// The place of the pile of new files, whose top one the hand opens or
    /// picks up there, or the Library's own icon. The pile itself lies above
    /// the button, so it can rise into the list.
    @ViewBuilder
    private var face: some View {
        if let top = stacked.first, let fileURL = top.finishedFileURL {
            Button(action: topHand.open) {
                // Holds the button's size, which the icon gives it.
                Image(systemName: "books.vertical")
                    .hidden()
            }
            .overlay {
                GeometryReader { proxy in
                    let size = BrowserSidebarLibraryStack.pileSize
                    BrowserDownloadFilePickUp(
                        fileURL: fileURL,
                        picture: BrowserDownloadThumbnail(download: top, style: .pile),
                        pictureFrame: CGRect(
                            x: (proxy.size.width - size) / 2, y: (proxy.size.height - size) / 2, width: size,
                            height: size),
                        hand: topHand)
                }
            }
            .help(Text(verbatim: top.filename))
            .accessibilityLabel(Text("Open \(top.filename)"))
        } else {
            Button(
                String(localized: BrowserUtilitySurface.library.title), systemImage: "books.vertical", action: toggle
            )
            .symbolVariant(isOpen ? .fill : .none)
            .symbolEffect(.bounce, value: reduceMotion ? nil : downloadFeedback?.arrivalCount)
            .help(Text(BrowserUtilitySurface.library.title))
            .transition(.scale(scale: CrestMotion.entranceScale).combined(with: .opacity))
        }
    }

    private var accessibilityValue: String {
        let state = isOpen ? String(localized: "Open") : String(localized: "Closed")
        guard !newDownloads.isEmpty else { return state }
        return String(localized: "\(state), \(newDownloads.count) new downloads")
    }
}
