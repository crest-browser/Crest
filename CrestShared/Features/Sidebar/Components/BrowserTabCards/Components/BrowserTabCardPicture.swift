import SwiftUI

/// A tab's page as a card draws it: the last picture Crest took of it, cut
/// from the top, or the tab's icon on a quiet ground while there is none.
///
/// The window's pictures say whether there is one to draw, as for a private
/// tab that was not shown since Crest opened. A Space that locks stays laid
/// out under its lock, so a card lets go of the picture it has then.
struct BrowserTabCardPicture: View {
    // MARK: - Types

    /// What a picture is asked for again after: another tab, a newer picture
    /// of it, a card of another width, or a Space that locks or unlocks.
    private struct Request: Equatable {
        let tabID: UUID
        let takenAt: Date?
        let width: CGFloat
        let isLocked: Bool
    }

    // MARK: - Static Variables

    /// How long after it was taken a picture still belongs to a page on its
    /// way into its card.
    private static let freshness: TimeInterval = 1

    /// How far a page reaches past its card's trailing edge. The last pixels of
    /// a picture can be blank where the page's width fell between two, which
    /// would draw a light line down the card.
    private static let trailingOverhang: CGFloat = 2

    // MARK: - Variables

    let tab: TabStateModel
    let context: BrowserSidebarListContext
    let size: CGSize
    var iconSize = BrowserTabCard.blankIconSize
    /// Whether the top of the page is dark, for the head above the picture to
    /// match, or nil while there is no picture.
    var topIsDark: Binding<Bool?> = .constant(nil)

    @Environment(\.browserTabPictures) private var pictures
    @Environment(\.browserSpaceContentIsLocked) private var isLocked
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The last picture that arrived, which stays until the next one is ready.
    @State private var arrived: BrowserTabPictureImage?

    // MARK: - Actions - Presentation

    var body: some View {
        let shown = isLocked ? nil : pictures?.readyPicture(for: tab.id, width: size.width) ?? arrived
        ZStack(alignment: .top) {
            blank
            if let shown {
                page(shown)
                    .id(shown.takenAt)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipped()
        .animation(reveal(shown), value: shown?.takenAt)
        .task(id: request) { await load() }
        .accessibilityHidden(true)
    }

    /// How `picture` takes the card's face: at once where it was only just
    /// taken, as the page itself is still shrinking into the card then, and
    /// fading in where it was read from the device.
    private func reveal(_ picture: BrowserTabPictureImage?) -> Animation? {
        if let picture, -picture.takenAt.timeIntervalSinceNow < Self.freshness { return nil }
        return CrestMotion.contentReveal.unlessReducingMotion(reduceMotion)
    }

    /// The card's face without a picture. It reads as the tab's own row does,
    /// a site's icon first.
    private var blank: some View {
        Rectangle()
            .fill(.primary.opacity(CrestOpacity.hover))
            .overlay {
                TabStateFaviconView(
                    tab: tab, favicons: context.favicons, profileID: context.profileID, size: iconSize
                )
                .font(.system(size: iconSize * 0.8))
                .foregroundStyle(.secondary)
            }
    }

    /// The page, as wide as the card, or wider where it is too short to fill
    /// the card's height. The card then shows where its lines begin.
    private func page(_ picture: BrowserTabPictureImage) -> some View {
        let width = max(size.width + Self.trailingOverhang, size.height / max(picture.aspectRatio, 0.01))
        return Image(decorative: picture.image, scale: 1)
            .resizable()
            .frame(width: width, height: width * picture.aspectRatio)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    // MARK: - Actions - Loading

    private var request: Request {
        Request(
            tabID: tab.id, takenAt: pictures?.pictures[tab.id]?.takenAt, width: size.width, isLocked: isLocked)
    }

    private func load() async {
        let picture = isLocked ? nil : await pictures?.picture(for: tab.id, width: size.width)
        guard !Task.isCancelled else { return }
        arrived = picture
        topIsDark.wrappedValue = picture?.topIsDark
    }
}
